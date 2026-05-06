package game.combat;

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
	public static inline var ORIGIN_X = 8;
	public static inline var ORIGIN_Y = 24;
	public static inline var ANIM_TICKS = 24;
	public static inline var AI_DELAY_TICKS = 12;

	public var grid:BattleGrid;
	public var units:Array<BattleUnit>;
	public var initiative:Initiative; // kept for round numbering / spell ticks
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

	public var roundNumber:Int = 1;
	public var currentSide:Side = Attacker;
	public var spent:Map<Int, Bool> = new Map();
	public var selectedUnit:BattleUnit = null;
	public var actionMenu:Array<ActionMenuItem> = [];
	public var aiMovePreviewPath:Array<Cell> = null;

	public function new(req:CombatRequest) {
		grid = new BattleGrid();
		units = [];
		terrainProfile = terrainProfileFor(req.terrain);
		deploy(req);
		initiative = new Initiative(units);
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

	function terrainProfileFor(terrain:TerrainType):TerrainProfile {
		return switch (terrain) {
			case Road, Dirt: TerrainProfile.road();
			case Rock, Rough: new TerrainProfile("Rough", 2);
			case Sand, Snow, Swamp: new TerrainProfile("Difficult", 1);
			case Water: new TerrainProfile("Water", 0);
			default: TerrainProfile.plain();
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
			terrain: terrainProfile,
			luck: Std.int(rngFn() * 10)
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
				bucket.push(new CreatureStack(u.creature, u.count));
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
			beginPreview(selectedUnit, selectedUnit.x, selectedUnit.y, null);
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

		if (t == null
			&& TacticalUnitDefs.get(selectedUnit.unitType).indirect
			&& activeOverlay.attackRangeFromHere[idx]) {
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
			if (t != null && canAttackFrom(unit, dx, dy, t, moved) && !menuHasAttackTarget(t)) {
				actionMenu.push(AttackTarget(t));
			}
		}
		actionMenu.push(WaitHere);
		actionMenu.push(DefendHere);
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
					case WaitHere:
						var path = pathTo(unit, dx, dy);
						spent.set(unit.id, true);
						selectedUnit = null;
						actionMenu = [];
						startResolving(Move(unit, path));
					case DefendHere:
						var path = pathTo(unit, dx, dy);
						spent.set(unit.id, true);
						selectedUnit = null;
						actionMenu = [];
						startResolving(MoveAndDefend(unit, path));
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
		return {x: Math.floor((px - ORIGIN_X) / BattleGrid.CELL), y: Math.floor((py - ORIGIN_Y) / BattleGrid.CELL)};
	}

	function canAttackFrom(unit:BattleUnit, fromX:Int, fromY:Int, target:BattleUnit, moved:Bool):Bool {
		if (target == null || target.side == unit.side || !target.isAlive()) return false;
		if (moved && !TacticalDamageModel.canAttackAfterMove(unit.unitType)) return false;
		var distance = Std.int(Math.abs(target.x - fromX) + Math.abs(target.y - fromY));
		return TacticalDamageModel.inRange(unit.unitType, distance)
			&& WeaponTable.canTarget(unit.unitType, target.unitType, unit.ammo);
	}
}

enum ActionMenuItem {
	AttackTarget(target:BattleUnit);
	WaitHere;
	DefendHere;
	CancelPreview;
}
