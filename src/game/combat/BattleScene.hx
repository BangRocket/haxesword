package game.combat;

import game.Layout;
import game.combat.Army;
import game.combat.CreatureStack;
import game.exploration.Hero;
import game.exploration.MapTile.TerrainType;

/**
 * Advance Wars-flavored combat scene:
 * - One side acts at a time. On the human's turn the player can pick
 *   any of their non-spent units in any order.
 * - Click a friendly unit to select it and see overlays.
 * - Click a destination cell (or an enemy) to enter MovePreview — the
 *   action menu opens with Attack / Wait / Cancel rows. The action
 *   is NOT committed until a row is picked. Right-click cancels.
 * - Once committed the unit is "spent" for this side-turn. Press E
 *   to end the side-turn early; AI then plays.
 *
 * HoMM3-style retaliation, defending bonus, and shooter shots are
 * preserved; per-round flags reset when a full round (both sides)
 * completes.
 */
class BattleScene {
	// Origin and viewport align directly with the chrome's play area: the
	// grid runs edge-to-edge between the side panels, top bar, and bottom
	// strip. Battle content draws first; chrome renders on top so any
	// bleed-over is covered by the panels.
	public static inline var ORIGIN_X = Layout.PLAY_X;
	public static inline var ORIGIN_Y = Layout.PLAY_Y;
	public static inline var VIEW_W   = Layout.PLAY_W;
	public static inline var VIEW_H   = Layout.PLAY_H;
	public static inline var ANIM_TICKS = 24;
	public static inline var AI_DELAY_TICKS = 12;
	public static inline var SCROLL_SPEED = 4;
	public static inline var SCROLL_EDGE_PX = 12;

	public var grid:BattleGrid;
	public var units:Array<BattleUnit>;
	public var phase:BattlePhase;
	public var activeOverlay:CellOverlay;
	public var terrainProfile:TerrainProfile;

	public var isAttackerAI:Bool = false;
	public var isDefenderAI:Bool = true;

	public var attackerHero:Hero;
	public var defenderHero:Hero;
	public var attackerMana:Int = 0;
	public var defenderMana:Int = 0;
	public var attackerCastThisRound:Bool = false;
	public var defenderCastThisRound:Bool = false;
	public var spellMode:Bool = false;

	public var hoverCell:Cell = {x: -1, y: -1};
	public var animTimer:Int = 0;
	public var aiDelay:Int = 0;
	public var lastResolutionLog:String = "Battle joined.";
	public var rngSeed:Float = 0.123456;
	public var fogOfWar:Bool = false;
	// Camera scroll in pixels. (0,0) means the top-left of the grid is at
	// (ORIGIN_X, ORIGIN_Y); scrolling shifts the visible window right/down.
	public var camPxX:Float = 0;
	public var camPxY:Float = 0;

	public var roundNumber:Int = 1;
	public var currentSide:Side = Attacker;
	public var spent:Map<Int, Bool> = new Map();
	public var selectedUnit:BattleUnit = null;
	public var actionMenu:Array<ActionMenuItem> = [];
	public var aiMovePreviewPath:Array<Cell> = null;

	public function new(req:CombatRequest) {
		grid = new BattleGrid();
		units = [];
		fogOfWar = req.fogOfWar;
		terrainProfile = baseTerrainFor(req.terrain);
		seedTerrain(req);
		deploy(req);
		attackerHero = req.attackerHero;
		defenderHero = req.defenderHero;
		attackerMana = attackerHero != null ? attackerHero.mana : 0;
		defenderMana = defenderHero != null ? defenderHero.mana : 0;
		Spells.init();
		// Attacker always opens.
		currentSide = Attacker;
		phase = SideTurn(Attacker);
		if (isAttackerAI) aiDelay = AI_DELAY_TICKS;
	}

	/**
	 * The side whose perspective is shown in the renderer. Picks the first
	 * non-AI side; falls back to currentSide for both-AI debug battles.
	 */
	public function viewingSide():Side {
		if (!isAttackerAI) return Attacker;
		if (!isDefenderAI) return Defender;
		return currentSide;
	}

	public function visibilityFor(side:Side):BattleVisibility {
		return BattleVisibility.compute(this, side);
	}

	function baseTerrainFor(terrain:TerrainType):TerrainProfile {
		return switch (terrain) {
			case Road, Dirt: TerrainProfile.road();
			default: TerrainProfile.plain();
		}
	}

	function seedTerrain(req:CombatRequest):Void {
		// Paint the whole grid with the base, then scatter features so each
		// battle has terrain to position around. Deployment columns (x=0,1
		// and W-2,W-1) stay clear so units always have a passable spawn.
		var base = terrainProfile;
		for (i in 0...grid.terrain.length) grid.terrain[i] = base;

		var rng = function():Float {
			rngSeed = (rngSeed * 9301.0 + 49297.0) % 233280.0;
			return rngSeed / 233280.0;
		};

		// Weather roll: 70% Clear, 15% Rain, 15% Snow.
		var w = rng();
		grid.weather = w < 0.70 ? Clear : (w < 0.85 ? Rain : Snow);
		var safe = function(x:Int, y:Int):Bool {
			return x >= 2 && x < BattleGrid.W - 2 && y >= 0 && y < BattleGrid.H;
		};

		var features:Array<{profile:TerrainProfile, count:Int, clump:Int}> = [
			{profile: TerrainProfile.woods(),    count: 5, clump: 2},
			{profile: TerrainProfile.rough(),    count: 2, clump: 1},
		];

		for (f in features) {
			var placed = 0;
			var attempts = 0;
			while (placed < f.count && attempts < 40) {
				attempts++;
				var x = 2 + Std.int(rng() * (BattleGrid.W - 4));
				var y = Std.int(rng() * BattleGrid.H);
				if (!safe(x, y)) continue;
				grid.setTerrain(x, y, f.profile);
				placed++;
				for (k in 0...f.clump) {
					var dx = Std.int(rng() * 3) - 1;
					var dy = Std.int(rng() * 3) - 1;
					if (safe(x + dx, y + dy)) grid.setTerrain(x + dx, y + dy, f.profile);
				}
			}
		}

		// River + bridge pass. Painted last so the line survives feature
		// scatter; bridge gives wheeled / tracked units exactly one crossing
		// to plan around. Vertical river occasionally for variety.
		var riverIsVertical = rng() < 0.5;
		if (riverIsVertical) {
			var rx = 4 + Std.int(rng() * (BattleGrid.W - 8));
			for (ry in 0...BattleGrid.H) {
				if (safe(rx, ry)) grid.setTerrain(rx, ry, TerrainProfile.river());
			}
			var by = Std.int(rng() * BattleGrid.H);
			if (safe(rx, by)) grid.setTerrain(rx, by, TerrainProfile.bridge());
		} else {
			var ry = 2 + Std.int(rng() * (BattleGrid.H - 4));
			for (rx in 2...(BattleGrid.W - 2)) {
				grid.setTerrain(rx, ry, TerrainProfile.river());
			}
			var bx = 2 + Std.int(rng() * (BattleGrid.W - 4));
			grid.setTerrain(bx, ry, TerrainProfile.bridge());
		}

		seedElevation(rng, safe);
	}

	/**
	 * Paint a small-plus +1 hill in the middle-ish of the map using the
	 * named ELEV1_R*_C* tiles from terrain_16. The plus footprint is
	 * 4×4 cells with the four corners empty — exactly mirroring the demo
	 * layout in the atlas. Future passes can place ELEV2 / ELEV3 chunks
	 * and ramp connectors with the same approach.
	 */
	function seedElevation(rng:Void->Float, safe:Int->Int->Bool):Void {
		// Anchor a single small-plus hill in the right half of the map so
		// the player has to scroll to see it on first load.
		var anchorX = BattleGrid.W - 8;
		var anchorY = 4 + Std.int(rng() * 4);
		paintElev1Plus(anchorX, anchorY, safe);

		// One valley patch on the left half so something interesting sits
		// near the human deployment.
		var vx = 4 + Std.int(rng() * 4);
		var vy = 2 + Std.int(rng() * (BattleGrid.H - 4));
		for (dy in -1...2) {
			for (dx in -1...2) {
				var x = vx + dx;
				var y = vy + dy;
				if (safe(x, y) && grid.elevationAt(x, y) == 0) grid.setElevation(x, y, -1);
			}
		}
	}

	/**
	 * Stamp an ELEV1 4×4 plus footprint anchored at top-left (ax, ay).
	 * The 12 populated cells get elevation = 1 and the matching named
	 * tile from `terrain_16`. Corners stay empty.
	 */
	function paintElev1Plus(ax:Int, ay:Int, safe:Int->Int->Bool):Void {
		for (r in 0...4) {
			for (c in 0...4) {
				// Skip the four corners of the 4x4 (the plus footprint).
				if ((r == 0 || r == 3) && (c == 0 || c == 3)) continue;
				var x = ax + c;
				var y = ay + r;
				if (!safe(x, y)) continue;
				grid.setElevation(x, y, 1);
				grid.setElevationTile(x, y, 'ELEV1_R${r}_C${c}');
			}
		}
	}

	function deploy(req:CombatRequest):Void {
		var nextId = 1;
		var att = req.attacker.stacks;
		for (i in 0...att.length) {
			var s = att[i];
			if (s == null || s.count <= 0) continue;
			var x = s.creature.isLarge ? 1 : 0;
			var y = i;
			if (y >= BattleGrid.H) break;
			var u = new BattleUnit(nextId++, s.creature, Attacker, s.count, x, y, 0);
			units.push(u);
			grid.placeUnit(u);
		}
		var def = req.defender.stacks;
		for (i in 0...def.length) {
			var s = def[i];
			if (s == null || s.count <= 0) continue;
			var x = s.creature.isLarge ? BattleGrid.W - 2 : BattleGrid.W - 1;
			var y = i;
			if (y >= BattleGrid.H) break;
			var u = new BattleUnit(nextId++, s.creature, Defender, s.count, x, y, 1);
			units.push(u);
			grid.placeUnit(u);
		}
	}

	public inline function isAISide(side:Side):Bool {
		return side == Attacker ? isAttackerAI : isDefenderAI;
	}

	public static inline var HERO_STAT_PCT_PER_POINT = 5;

	public function heroAtkMod(side:Side, unitType:TacticalUnitType):Int {
		var hero = side == Attacker ? attackerHero : defenderHero;
		if (hero == null) return 100;
		var doctrineDelta = hero.doctrine != null ? hero.doctrine.atk(Doctrine.categoryOf(unitType)) : 0;
		return 100 + hero.attack * HERO_STAT_PCT_PER_POINT + doctrineDelta;
	}

	public function heroDefMod(side:Side, unitType:TacticalUnitType):Int {
		var hero = side == Attacker ? attackerHero : defenderHero;
		if (hero == null) return 100;
		var doctrineDelta = hero.doctrine != null ? hero.doctrine.def(Doctrine.categoryOf(unitType)) : 0;
		return 100 + hero.defense * HERO_STAT_PCT_PER_POINT + doctrineDelta;
	}
	public inline function bothSidesAI():Bool return isAttackerAI && isDefenderAI;
	public inline function isSpent(u:BattleUnit):Bool return spent.exists(u.id);

	// -------- main tick --------

	public function tick():Void {
		switch (phase) {
			case SideTurn(side):
				if (isAISide(side)) {
					if (aiDelay > 0) { aiDelay--; return; }
					if (!processOneAIUnit(side)) {
						flipSide();
					}
				}
			case ResolvingAction(action):
				if (animTimer > 0) animTimer--;
				if (animTimer <= 0) {
					applyAction(action);
					aiMovePreviewPath = null;
					var w = checkWinner();
					if (w != null) { phase = Resolved(w); return; }
					phase = SideTurn(currentSide);
					if (isAISide(currentSide)) aiDelay = AI_DELAY_TICKS;
				}
			case Resolved(_), Deploying, MovePreview(_, _, _, _):
		}
	}

	function processOneAIUnit(side:Side):Bool {
		for (u in units) {
			if (u.side != side || !u.isAlive() || isSpent(u)) continue;
			var action = BattleAI.choose(u, this);
			trace('[combat] ai ${u.creature.name} chose ${action}');
			aiMovePreviewPath = previewPathForAction(u, action);
			spent.set(u.id, true);
			startResolving(action);
			return true;
		}
		return false;
	}

	function flipSide():Void {
		spent = new Map();
		spellMode = false;
		selectedUnit = null;
		activeOverlay = null;
		aiMovePreviewPath = null;
		actionMenu = [];
		if (currentSide == Attacker) {
			currentSide = Defender;
		} else {
			currentSide = Attacker;
			roundNumber++;
			attackerCastThisRound = false;
			defenderCastThisRound = false;
		}
		// Defend stance survives the enemy's intervening turn but drops the
		// moment the defender's own side is up to act again.
		for (u in units) {
			if (u.side == currentSide && u.isAlive()) u.defending = false;
		}
		phase = SideTurn(currentSide);
		if (isAISide(currentSide)) aiDelay = AI_DELAY_TICKS;
	}

	function startResolving(a:BattleAction):Void {
		animTimer = ANIM_TICKS;
		phase = ResolvingAction(a);
	}

	function previewPathForAction(unit:BattleUnit, action:BattleAction):Array<Cell> {
		var dest:Cell = null;
		switch (action) {
			case Move(_, path), MoveAndAttack(_, path, _), MoveAndDefend(_, path):
				if (path.length > 0) dest = path[path.length - 1];
			default:
		}
		if (dest == null || (dest.x == unit.x && dest.y == unit.y)) return null;
		var overlay = CellOverlay.compute(unit, grid);
		var target = grid.cellIndex(dest.x, dest.y);
		if (!overlay.reachable[target]) return null;

		var path:Array<Cell> = [];
		var idx = target;
		while (idx >= 0) {
			var prev = overlay.predecessor[idx];
			if (prev < 0) break;
			path.unshift({x: idx % BattleGrid.W, y: Std.int(idx / BattleGrid.W)});
			idx = prev;
		}
		return path.length > 0 ? path : null;
	}

	function pathTo(unit:BattleUnit, dx:Int, dy:Int):Array<Cell> {
		if (dx == unit.x && dy == unit.y) return [];
		var overlay = activeOverlay != null ? activeOverlay : CellOverlay.compute(unit, grid);
		var target = grid.cellIndex(dx, dy);
		if (!overlay.reachable[target]) return [{x: dx, y: dy}];

		var path:Array<Cell> = [];
		var idx = target;
		while (idx >= 0) {
			var prev = overlay.predecessor[idx];
			if (prev < 0) break;
			path.unshift({x: idx % BattleGrid.W, y: Std.int(idx / BattleGrid.W)});
			idx = prev;
		}
		return path.length > 0 ? path : [{x: dx, y: dy}];
	}

	function applyAction(a:BattleAction):Void {
		switch (a) {
			case Move(unit, path):
				if (path.length > 0) {
					var dest = path[path.length - 1];
					grid.moveUnit(unit, dest.x, dest.y, unit.facing);
				}
				lastResolutionLog = '${unit.tacticalName()} moves';
			case MoveAndAttack(unit, path, target):
				if (path.length > 0) {
					var dest = path[path.length - 1];
					grid.moveUnit(unit, dest.x, dest.y, unit.facing);
				}
				var attackWasDirect = !TacticalUnitDefs.get(unit.unitType).indirect;
				var distance = manhattan(unit, target);
				resolveStrike(unit, target);
				if (TacticalDamageModel.canCounter(unit.unitType, target.unitType, distance, attackWasDirect, target.internalHp, target.ammo)) {
					resolveStrike(target, unit);
				}
			case MoveAndDefend(unit, path):
				if (path.length > 0) {
					var dest = path[path.length - 1];
					grid.moveUnit(unit, dest.x, dest.y, unit.facing);
				}
				unit.defending = true;
				lastResolutionLog = '${unit.tacticalName()} moves and defends';
			case Shoot(attacker, target):
				resolveStrike(attacker, target);
			case Wait(unit):
				lastResolutionLog = '${unit.tacticalName()} waits';
			case Defend(unit):
				unit.defending = true;
				lastResolutionLog = '${unit.tacticalName()} defends';
		}
	}

	function resolveStrike(attacker:BattleUnit, defender:BattleUnit):Void {
		if (!attacker.isAlive() || !defender.isAlive()) return;
		var rngFn = function():Float {
			rngSeed = (rngSeed * 9301.0 + 49297.0) % 233280.0;
			return rngSeed / 233280.0;
		};
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: attacker.unitType,
			attackerHp: attacker.internalHp,
			attackerAmmo: attacker.ammo,
			defenderType: defender.unitType,
			defenderHp: defender.internalHp,
			terrain: grid.terrainAt(defender.x, defender.y),
			luck: Std.int(rngFn() * 10),
			defenderDefending: defender.defending,
			attackerAtkMod: heroAtkMod(attacker.side, attacker.unitType),
			defenderDefMod: heroDefMod(defender.side, defender.unitType)
		});
		if (TacticalDamageModel.weaponUsesPrimaryAmmo(attacker.unitType, defender.unitType, attacker.ammo)) {
			attacker.ammo--;
			if (attacker.ammo < 0) attacker.ammo = 0;
		}
		defender.applyHpDamage(damage);
		if (!defender.isAlive()) grid.removeUnit(defender);
		lastResolutionLog = '${attacker.tacticalName()} ${attacker.visualHp()}HP hits ${defender.tacticalName()} for ${damage}HP';
	}

	function manhattan(a:BattleUnit, b:BattleUnit):Int {
		return Std.int(Math.abs(a.x - b.x) + Math.abs(a.y - b.y));
	}

	function checkWinner():Null<Side> {
		var aLive = false, dLive = false;
		for (u in units) {
			if (!u.isAlive()) continue;
			if (u.side == Attacker) aLive = true; else dLive = true;
		}
		if (!aLive && !dLive) return Attacker;
		if (!aLive) return Defender;
		if (!dLive) return Attacker;
		return null;
	}

	public inline function isResolved():Bool return switch (phase) { case Resolved(_): true; default: false; };
	public function winner():Null<Side> return switch (phase) { case Resolved(w): w; default: null; };

	public function buildResult():CombatResult {
		var attackerStacks:Array<CreatureStack> = [];
		var defenderStacks:Array<CreatureStack> = [];
		var attackerXp = 0;
		var defenderXp = 0;
		for (u in units) {
			if (u.isAlive()) {
				var bucket = u.side == Attacker ? attackerStacks : defenderStacks;
				bucket.push(new CreatureStack(u.creature, u.survivorCount()));
			} else {
				if (u.side == Attacker) defenderXp += u.creature.hp * (u.creature.tier);
				else                    attackerXp += u.creature.hp * (u.creature.tier);
			}
		}
		var w = winner();
		return new CombatResult(w == null ? Attacker : w, new Army(attackerStacks), new Army(defenderStacks),
			attackerXp, defenderXp);
	}

	// -------- player-side input --------

	public function setHover(cellX:Int, cellY:Int):Void {
		hoverCell = {x: cellX, y: cellY};
	}

	public function commitClick(cellX:Int, cellY:Int):Void {
		if (!grid.inBounds(cellX, cellY)) return;
		switch (phase) {
			case SideTurn(side) if (!isAISide(side)):
				handleSelectionClick(cellX, cellY);
			case MovePreview(_, _, _, _):
				// Action-menu clicks are routed from BattleRenderer/Game via pickActionMenu.
			default:
		}
	}

	function handleSelectionClick(cx:Int, cy:Int):Void {
		var t = grid.unitAt(cx, cy);

		// Spell mode: any click on an enemy unit casts the active spell.
		if (spellMode && t != null && t.side != currentSide && t.isAlive()) {
			castMagicArrow(currentSide, t);
			return;
		}

		if (selectedUnit != null && t == selectedUnit && t.isAlive() && !isSpent(t)) {
			selectedUnit = null;
			activeOverlay = null;
			actionMenu = [];
			return;
		}

		// Pick / switch a friendly unit.
		if (t != null && t.side == currentSide && t.isAlive() && !isSpent(t)) {
			selectedUnit = t;
			activeOverlay = CellOverlay.compute(t, grid);
			return;
		}

		if (selectedUnit == null || isSpent(selectedUnit)) return;

		var idx = grid.cellIndex(cx, cy);

		// Indirect "fire from current position" preview: only fires when the
		// clicked cell is in attack range AND not movable-to. If it's also
		// reachable, the move branch below wins (otherwise an indirect unit
		// could never *move* into its own attack-radius donut, which for a
		// Catapult is most cells at distance 2-3).
		if (t == null
			&& TacticalUnitDefs.get(selectedUnit.unitType).indirect
			&& activeOverlay.attackRangeFromHere[idx]
			&& !activeOverlay.reachable[idx]) {
			beginPreview(selectedUnit, selectedUnit.x, selectedUnit.y, null);
			return;
		}

		// Click an enemy attackable from the current tile.
		if (t != null && t.side != currentSide && t.isAlive()
			&& activeOverlay.attackableFromHere[idx]) {
			beginPreview(selectedUnit, selectedUnit.x, selectedUnit.y, t);
			return;
		}

		// Click an enemy reachable via move-then-strike.
		if (t != null && t.side != currentSide && t.isAlive()
			&& activeOverlay.attackableFromMove[idx]) {
			var approach = activeOverlay.optimalApproachCell[idx];
			var ax = approach % BattleGrid.W;
			var ay = Std.int(approach / BattleGrid.W);
			beginPreview(selectedUnit, ax, ay, t);
			return;
		}

		// Click an empty reachable tile → preview a plain move.
		if (t == null && activeOverlay.reachable[idx]) {
			beginPreview(selectedUnit, cx, cy, null);
			return;
		}

		// Click on anything irrelevant (out-of-range tile, friendly we
		// can't act on, etc.) deselects so the player isn't stuck.
		selectedUnit = null;
		activeOverlay = null;
		actionMenu = [];
	}

	function beginPreview(unit:BattleUnit, dx:Int, dy:Int, target:BattleUnit):Void {
		phase = MovePreview(unit, dx, dy, target);
		buildActionMenu(unit, dx, dy, target);
	}

	function buildActionMenu(unit:BattleUnit, dx:Int, dy:Int, primaryTarget:BattleUnit):Void {
		actionMenu = [];
		var moved = dx != unit.x || dy != unit.y;
		if (primaryTarget != null && canAttackFrom(unit, dx, dy, primaryTarget, moved)) {
			actionMenu.push(AttackTarget(primaryTarget));
		}
		for (t in grid.occupants) {
			if (t == null || t.side == unit.side || !t.isAlive()) continue;
			if (!canAttackFrom(unit, dx, dy, t, moved) || menuHasAttackTarget(t)) continue;
			actionMenu.push(AttackTarget(t));
		}
		// Move only appears when the preview destination differs from the
		// unit's current cell — there's nothing to commit otherwise.
		if (moved) actionMenu.push(MoveOnly);
		// Defend / Wait are stationary actions; they discard the preview
		// destination and act on the unit's current cell.
		actionMenu.push(DefendInPlace);
		actionMenu.push(WaitInPlace);
		actionMenu.push(CancelPreview);
	}

	function menuHasAttackTarget(target:BattleUnit):Bool {
		for (item in actionMenu) {
			switch (item) {
				case AttackTarget(t) if (t == target):
					return true;
				default:
			}
		}
		return false;
	}

	public function pickActionMenu(idx:Int):Void {
		if (idx < 0 || idx >= actionMenu.length) return;
		switch (phase) {
			case MovePreview(unit, dx, dy, _):
				switch (actionMenu[idx]) {
					case AttackTarget(t):
						var path = pathTo(unit, dx, dy);
						spent.set(unit.id, true);
						selectedUnit = null;
						actionMenu = [];
						startResolving(MoveAndAttack(unit, path, t));
					case MoveOnly:
						var path = pathTo(unit, dx, dy);
						spent.set(unit.id, true);
						selectedUnit = null;
						actionMenu = [];
						startResolving(Move(unit, path));
					case DefendInPlace:
						spent.set(unit.id, true);
						selectedUnit = null;
						actionMenu = [];
						startResolving(Defend(unit));
					case WaitInPlace:
						spent.set(unit.id, true);
						selectedUnit = null;
						actionMenu = [];
						startResolving(Wait(unit));
					case CancelPreview:
						cancelPreview();
				}
			default:
		}
	}

	public function cancelPreview():Void {
		switch (phase) {
			case MovePreview(_, _, _, _):
				phase = SideTurn(currentSide);
				actionMenu = [];
			case SideTurn(side) if (!isAISide(side)):
				if (spellMode) { spellMode = false; return; }
				if (selectedUnit != null) {
					selectedUnit = null;
					activeOverlay = null;
					actionMenu = [];
				}
			default:
		}
	}

	public function endSideTurn():Void {
		// If an action preview is open, cancel it first so the player can
		// always end their turn with a single E press.
		switch (phase) {
			case MovePreview(_, _, _, _):
				cancelPreview();
			default:
		}
		switch (phase) {
			case SideTurn(side) if (!isAISide(side)):
				flipSide();
			default:
		}
	}

	/** Toggle spell-mode for the active human side. Next click selects target. */
	public function toggleSpellMode():Void {
		switch (phase) {
			case SideTurn(side) if (!isAISide(side)):
				if (!canCast(side)) return;
				spellMode = !spellMode;
			default:
				spellMode = false;
		}
	}

	public function canCast(side:Side):Bool {
		var hero = side == Attacker ? attackerHero : defenderHero;
		var mana = side == Attacker ? attackerMana : defenderMana;
		var alreadyCast = side == Attacker ? attackerCastThisRound : defenderCastThisRound;
		return hero != null && !alreadyCast && mana >= Spells.MAGIC_ARROW.manaCost;
	}

	function castMagicArrow(side:Side, target:BattleUnit):Void {
		var hero = side == Attacker ? attackerHero : defenderHero;
		if (hero == null) return;
		var damage = hero.spellPower * Spells.MAGIC_ARROW.basePower;
		target.applyHpDamage(damage);
		if (!target.isAlive()) grid.removeUnit(target);

		if (side == Attacker) {
			attackerMana -= Spells.MAGIC_ARROW.manaCost;
			attackerCastThisRound = true;
		} else {
			defenderMana -= Spells.MAGIC_ARROW.manaCost;
			defenderCastThisRound = true;
		}
		spellMode = false;
		lastResolutionLog = '${hero.name} casts Magic Arrow on ${target.tacticalName()} for ${damage}HP';
	}

	public function previewAction(cellX:Int, cellY:Int):Null<DamageForecast> {
		switch (phase) {
			case SideTurn(side) if (!isAISide(side)):
				if (selectedUnit == null) return null;
				if (!grid.inBounds(cellX, cellY)) return null;
				var idx = grid.cellIndex(cellX, cellY);
				var t = grid.unitAt(cellX, cellY);
				if (t == null || t.side == selectedUnit.side || !t.isAlive()) return null;
				if (activeOverlay.attackableFromHere[idx] || activeOverlay.attackableFromMove[idx]) {
					return DamageForecast.preview(MoveAndAttack(selectedUnit, [], t), this);
				}
			default:
		}
		return null;
	}

	public inline function pixelToCell(px:Int, py:Int):Cell {
		return {
			x: Math.floor((px - ORIGIN_X + camPxX) / BattleGrid.CELL),
			y: Math.floor((py - ORIGIN_Y + camPxY) / BattleGrid.CELL)
		};
	}

	/**
	 * Edge-scroll the camera based on where the mouse is inside the play
	 * viewport. Called once per tick from CombatDirector.
	 */
	public function tickCamera(mouseX:Int, mouseY:Int):Void {
		var left = ORIGIN_X;
		var right = ORIGIN_X + VIEW_W;
		var top = ORIGIN_Y;
		var bottom = ORIGIN_Y + VIEW_H;
		if (mouseX >= left && mouseX <= right && mouseY >= top && mouseY <= bottom) {
			if (mouseX < left + SCROLL_EDGE_PX)        camPxX -= SCROLL_SPEED;
			else if (mouseX > right - SCROLL_EDGE_PX)  camPxX += SCROLL_SPEED;
			if (mouseY < top + SCROLL_EDGE_PX)         camPxY -= SCROLL_SPEED;
			else if (mouseY > bottom - SCROLL_EDGE_PX) camPxY += SCROLL_SPEED;
		}
		clampCamera();
	}

	public function clampCamera():Void {
		var maxX = (BattleGrid.W * BattleGrid.CELL) - VIEW_W;
		var maxY = (BattleGrid.H * BattleGrid.CELL) - VIEW_H;
		if (maxX < 0) maxX = 0;
		if (maxY < 0) maxY = 0;
		if (camPxX < 0) camPxX = 0;
		if (camPxX > maxX) camPxX = maxX;
		if (camPxY < 0) camPxY = 0;
		if (camPxY > maxY) camPxY = maxY;
	}

	function canAttackFrom(unit:BattleUnit, fromX:Int, fromY:Int, target:BattleUnit, moved:Bool):Bool {
		if (target == null || target.side == unit.side || !target.isAlive()) return false;
		if (moved && !TacticalDamageModel.canAttackAfterMove(unit.unitType)) return false;
		var distance = Std.int(Math.abs(target.x - fromX) + Math.abs(target.y - fromY));
		if (!TacticalDamageModel.inRange(unit.unitType, distance)) return false;
		if (!WeaponTable.canTarget(unit.unitType, target.unitType, unit.ammo)) return false;
		if (distance > 1 && !grid.hasLineOfSight(fromX, fromY, target.x, target.y)) return false;
		return true;
	}
}

enum ActionMenuItem {
	AttackTarget(target:BattleUnit);
	MoveOnly;        // commit the previewed move, no other action
	DefendInPlace;   // ignore preview destination; stay put with +def
	WaitInPlace;     // ignore preview destination; stay put, no action
	CancelPreview;
}
