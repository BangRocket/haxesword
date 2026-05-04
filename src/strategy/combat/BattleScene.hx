package strategy.combat;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import engine.level.tile.Tile;
import strategy.army.Army;
import strategy.army.CreatureStack;
import strategy.world.Hero;

class BattleScene {
	public static inline var ORIGIN_X = 8;
	public static inline var ORIGIN_Y = 24;
	public static inline var ANIM_TICKS = 18;
	public static inline var AI_DELAY_TICKS = 12;

	public var grid:BattleGrid;
	public var units:Array<BattleUnit>;
	public var initiative:Initiative;
	public var phase:BattlePhase;
	public var activeOverlay:CellOverlay;
	// Phase 15: when both sides are AI the scene plays out automatically
	// and the engine auto-dismisses the result screen.
	public var isAttackerAI:Bool = false;
	public var isDefenderAI:Bool = true;
	// Phase 17 spell vertical slice — track each side's hero, mana,
	// and whether they've cast this round.
	public var attackerHero:Hero;
	public var defenderHero:Hero;
	public var attackerMana:Int = 0;
	public var defenderMana:Int = 0;
	public var attackerCastThisRound:Bool = false;
	public var defenderCastThisRound:Bool = false;
	public var spellMode:Bool = false;
	public var lastRoundSeen:Int = 1;
	public var hoverCell:Cell = {x: -1, y: -1};
	public var animTimer:Int = 0;
	public var aiDelay:Int = 0;
	public var lastResolutionLog:String = "Battle joined.";
	public var rngSeed:Float = 0.123456;

	public function new(req:CombatRequest) {
		grid = new BattleGrid();
		units = [];
		deploy(req);
		initiative = new Initiative(units);
		phase = Deploying;
		attackerHero = req.attackerHero;
		defenderHero = req.defenderHero;
		attackerMana = attackerHero != null ? attackerHero.mana : 0;
		defenderMana = defenderHero != null ? defenderHero.mana : 0;
		Spells.init();
		beginNextActorTurn();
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

	public inline function isAI(u:BattleUnit):Bool {
		return u.side == Attacker ? isAttackerAI : isDefenderAI;
	}
	public inline function bothSidesAI():Bool return isAttackerAI && isDefenderAI;

	public function tick():Void {
		switch (phase) {
			case AwaitingAction(unit):
				if (!unit.isAlive()) {
					initiative.advance();
					beginNextActorTurn();
					return;
				}
				if (isAI(unit)) {
					if (aiDelay > 0) { aiDelay--; return; }
					var action = BattleAI.choose(unit, this);
					startResolving(action);
				}
			case ResolvingAction(action):
				if (animTimer > 0) animTimer--;
				if (animTimer <= 0) {
					applyAction(action);
					initiative.advance();
					beginNextActorTurn();
				}
			case Resolved(_), Deploying:
		}
	}

	function beginNextActorTurn():Void {
		while (!initiative.isEmpty() && !initiative.current().isAlive()) initiative.advance();
		if (initiative.isEmpty()) initiative.startRound(units);
		while (!initiative.isEmpty() && !initiative.current().isAlive()) initiative.advance();
		// Reset per-round flags when initiative ticks over to a new round.
		if (initiative.roundNumber != lastRoundSeen) {
			attackerCastThisRound = false;
			defenderCastThisRound = false;
			lastRoundSeen = initiative.roundNumber;
		}
		spellMode = false;

		var w = checkWinner();
		if (w != null) { phase = Resolved(w); return; }

		var u = initiative.current();
		activeOverlay = CellOverlay.compute(u, grid);
		aiDelay = isAI(u) ? AI_DELAY_TICKS : 0;
		phase = AwaitingAction(u);
	}

	function startResolving(a:BattleAction):Void {
		animTimer = ANIM_TICKS;
		phase = ResolvingAction(a);
	}

	function applyAction(a:BattleAction):Void {
		switch (a) {
			case Move(unit, path):
				if (path.length > 0) {
					var dest = path[path.length - 1];
					grid.moveUnit(unit, dest.x, dest.y, unit.facing);
				}
				lastResolutionLog = '${unit.creature.name} moves';
			case MoveAndAttack(unit, path, target):
				if (path.length > 0) {
					var dest = path[path.length - 1];
					grid.moveUnit(unit, dest.x, dest.y, unit.facing);
				}
				resolveStrike(unit, target);
				if (target.isAlive() && target.retaliationsLeft > 0) {
					target.retaliationsLeft--;
					resolveStrike(target, unit);
				}
			case Shoot(attacker, target):
				attacker.shotsLeft--;
				resolveStrike(attacker, target);
			case Wait(unit):
				lastResolutionLog = '${unit.creature.name} waits';
			case Defend(unit):
				unit.defending = true;
				lastResolutionLog = '${unit.creature.name} defends';
		}
	}

	function resolveStrike(attacker:BattleUnit, defender:BattleUnit):Void {
		if (!attacker.isAlive() || !defender.isAlive()) return;
		var rngFn = function():Float {
			rngSeed = (rngSeed * 9301.0 + 49297.0) % 233280.0;
			return rngSeed / 233280.0;
		};
		var r = DamageModel.rollMelee(attacker, defender, rngFn);
		defender.count -= r.killed;
		if (defender.count < 0) defender.count = 0;
		defender.topHp = r.defenderTopHpAfter;
		if (!defender.isAlive()) grid.removeUnit(defender);
		lastResolutionLog = '${attacker.creature.name} (${attacker.count}) hits ${defender.creature.name} for ${r.damage} (${r.killed} slain)';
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

	/**
	 * After a battle resolves, collect surviving stacks per side. Phase 11
	 * uses this to push survivors back into the hero's army and remove the
	 * defeated wandering stack from the map.
	 */
	public function buildResult():CombatResult {
		var attackerStacks:Array<CreatureStack> = [];
		var defenderStacks:Array<CreatureStack> = [];
		// XP gained by the winning side equals total HP of slain enemies.
		var attackerXp = 0;
		var defenderXp = 0;
		for (u in units) {
			if (u.isAlive()) {
				var bucket = u.side == Attacker ? attackerStacks : defenderStacks;
				bucket.push(new CreatureStack(u.creature, u.count));
			} else {
				// XP credited to the OTHER side per slain creature.
				if (u.side == Attacker) defenderXp += u.creature.hp * (u.creature.tier);
				else                    attackerXp += u.creature.hp * (u.creature.tier);
			}
		}
		var w = winner();
		return new CombatResult(w == null ? Attacker : w, new Army(attackerStacks), new Army(defenderStacks),
			attackerXp, defenderXp);
	}

	public function setHover(cellX:Int, cellY:Int):Void {
		hoverCell = {x: cellX, y: cellY};
	}

	public function commitClick(cellX:Int, cellY:Int):Void {
		switch (phase) {
			case AwaitingAction(unit) if (!isAI(unit)):
				if (!grid.inBounds(cellX, cellY)) return;
				var idx = grid.cellIndex(cellX, cellY);
				var t = grid.unitAt(cellX, cellY);

				// Spell mode short-circuits movement: click an enemy to cast.
				if (spellMode && t != null && t.side != unit.side && t.isAlive()) {
					castMagicArrow(unit.side, t);
					return;
				}

				if (t != null && t.side != unit.side && t.isAlive()) {
					if (unit.creature.isShooter && unit.shotsLeft > 0 && activeOverlay.attackableFromHere[idx]) {
						startResolving(Shoot(unit, t));
						return;
					}
					if (activeOverlay.attackableFromHere[idx]) {
						startResolving(MoveAndAttack(unit, [], t));
						return;
					}
					if (activeOverlay.attackableFromMove[idx]) {
						var approach = activeOverlay.optimalApproachCell[idx];
						var ax = approach % BattleGrid.W;
						var ay = Std.int(approach / BattleGrid.W);
						startResolving(MoveAndAttack(unit, [{x: ax, y: ay}], t));
						return;
					}
				} else if (t == null && activeOverlay.reachable[idx]) {
					startResolving(Move(unit, [{x: cellX, y: cellY}]));
				}
			default:
		}
	}

	public function commitWait():Void {
		switch (phase) {
			case AwaitingAction(unit) if (!isAI(unit) && !unit.waited):
				initiative.moveCurrentToEnd();
				lastResolutionLog = '${unit.creature.name} waits';
				beginNextActorTurn();
			default:
		}
	}

	public function commitDefend():Void {
		switch (phase) {
			case AwaitingAction(unit) if (!isAI(unit)):
				startResolving(Defend(unit));
			default:
		}
	}

	/** Toggle spell-mode for the active human side. Next click selects target. */
	public function toggleSpellMode():Void {
		switch (phase) {
			case AwaitingAction(unit) if (!isAI(unit)):
				if (!canCast(unit.side)) return;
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
		var r = DamageModel.killCalc(damage, target);
		target.count -= r.killed;
		if (target.count < 0) target.count = 0;
		target.topHp = r.defenderTopHpAfter;
		if (!target.isAlive()) grid.removeUnit(target);

		if (side == Attacker) {
			attackerMana -= Spells.MAGIC_ARROW.manaCost;
			attackerCastThisRound = true;
		} else {
			defenderMana -= Spells.MAGIC_ARROW.manaCost;
			defenderCastThisRound = true;
		}
		spellMode = false;
		lastResolutionLog = '${hero.name} casts Magic Arrow on ${target.creature.name} for ${damage} (${r.killed} slain)';
	}

	public function previewAction(cellX:Int, cellY:Int):Null<DamageForecast> {
		switch (phase) {
			case AwaitingAction(unit) if (!isAI(unit)):
				if (!grid.inBounds(cellX, cellY)) return null;
				var idx = grid.cellIndex(cellX, cellY);
				var t = grid.unitAt(cellX, cellY);
				if (t == null || t.side == unit.side || !t.isAlive()) return null;
				if (unit.creature.isShooter && unit.shotsLeft > 0 && activeOverlay.attackableFromHere[idx]) {
					return DamageForecast.preview(Shoot(unit, t), this);
				}
				if (activeOverlay.attackableFromHere[idx] || activeOverlay.attackableFromMove[idx]) {
					return DamageForecast.preview(MoveAndAttack(unit, [], t), this);
				}
			default:
		}
		return null;
	}

	public function render(screen:Screen):Void {
		var grassId = Tile.grass.spriteId;
		var bgCol      = Color.get(0, 232, 232, 232);
		var blueCol    = Color.get(0, 224, 234, 244);
		var orangeCol  = Color.get(0, 542, 543, 532);
		var redCol     = Color.get(0, 522, 521, 511);
		var hoverCol   = Color.get(0, 555, 555, 555);

		for (y in 0...BattleGrid.H) {
			for (x in 0...BattleGrid.W) {
				var col = bgCol;
				var idx = grid.cellIndex(x, y);
				if (activeOverlay != null) {
					if      (activeOverlay.attackableFromHere[idx]) col = redCol;
					else if (activeOverlay.attackableFromMove[idx]) col = orangeCol;
					else if (activeOverlay.reachable[idx])          col = blueCol;
				}
				if (x == hoverCell.x && y == hoverCell.y) col = hoverCol;
				for (qy in 0...2) for (qx in 0...2) {
					screen.renderSpriteColored(
						ORIGIN_X + x * BattleGrid.CELL + qx * 8,
						ORIGIN_Y + y * BattleGrid.CELL + qy * 8,
						grassId, col, 0);
				}
			}
		}

		// Cell grid lines (light) — using letter '.' as a marker dot in cell centers? skip for now.

		// Units (letter glyph + count).
		for (u in units) {
			if (!u.isAlive()) continue;
			var letter = u.creature.name.charAt(0);
			var col = u.side == Attacker
				? Color.get(-1, 145, 145, 145)
				: Color.get(-1, 511, 511, 511);
			var px = ORIGIN_X + u.x * BattleGrid.CELL;
			var py = ORIGIN_Y + u.y * BattleGrid.CELL;
			Font.draw(letter, screen, px + 4, py + 1, col);
			Font.draw('${u.count}', screen, px, py + 9, col);
		}

		// Active-unit highlight cursor
		switch (phase) {
			case AwaitingAction(u):
				var hi = Color.get(-1, 555, 550, 530);
				Font.draw(">", screen, ORIGIN_X + u.x * BattleGrid.CELL - 6, ORIGIN_Y + u.y * BattleGrid.CELL + 4, hi);
			default:
		}

		// HUD top
		var col      = Color.get(0, 555, 555, 555);
		var dim      = Color.get(0, 333, 333, 333);
		var youCol   = Color.get(0, 252, 252, 252);
		var aiCol    = Color.get(0, 522, 522, 522);
		var phaseLabel = switch (phase) {
			case AwaitingAction(u): '${u.creature.name} (${u.side == Attacker ? "Atk" : "Def"})  spd ${u.creature.speed}  shots ${u.shotsLeft}';
			case ResolvingAction(_): "...resolving";
			case Resolved(w): w == Attacker ? "ATTACKER WINS - Enter to dismiss" : "DEFENDER WINS - Enter to dismiss";
			case Deploying: "deploying...";
		};
		Font.draw('Round ${initiative.roundNumber}   $phaseLabel', screen, 0, 0, col);
		Font.draw(lastResolutionLog, screen, 0, 8, dim);

		// Big banner for whose turn it is, so the player knows when to click.
		switch (phase) {
			case AwaitingAction(u):
				if (isAI(u)) Font.draw('AI TURN - please wait', screen, BattleScene.ORIGIN_X, BattleScene.ORIGIN_Y - 8, aiCol);
				else         Font.draw('YOUR TURN - click blue to move, orange/red to strike', screen, BattleScene.ORIGIN_X, BattleScene.ORIGIN_Y - 8, youCol);
			default:
		}

		// Forecast tooltip near bottom.
		switch (phase) {
			case AwaitingAction(unit) if (!isAI(unit)):
				if (grid.inBounds(hoverCell.x, hoverCell.y)) {
					var f = previewAction(hoverCell.x, hoverCell.y);
					if (f != null) {
						Font.draw('Dmg ${f.minDamage}-${f.maxDamage}  Kill ${f.killsMin}-${f.killsMax} (avg ${f.killsMid})',
							screen, 0, screen.h - 24, col);
						if (f.willTriggerRetaliation) {
							Font.draw('Counter ${f.counterMinDamage}-${f.counterMaxDamage}  Kill ${f.counterKillsMin}-${f.counterKillsMax}',
								screen, 0, screen.h - 16, dim);
						}
					}
				}
			default:
		}
		// Spell HUD: only show when the active actor's hero can still cast.
		switch (phase) {
			case AwaitingAction(unit) if (!isAI(unit)):
				var hero = unit.side == Attacker ? attackerHero : defenderHero;
				var mana = unit.side == Attacker ? attackerMana : defenderMana;
				var alreadyCast = unit.side == Attacker ? attackerCastThisRound : defenderCastThisRound;
				if (hero != null) {
					var label = spellMode
						? '[SPELL MODE] click an enemy   M cancel'
						: alreadyCast
							? 'Mana ${mana}   (already cast this round)'
							: 'Mana ${mana}/${hero.knowledge * 10}   [M] Magic Arrow (${Spells.MAGIC_ARROW.manaCost} mana, ${hero.spellPower * Spells.MAGIC_ARROW.basePower} dmg)';
					var spellCol = spellMode
						? Color.get(0, 525, 525, 525)
						: alreadyCast || mana < Spells.MAGIC_ARROW.manaCost ? dim : col;
					Font.draw(label, screen, 0, 16, spellCol);
				}
			default:
		}
		Font.draw('[click] act   [W]ait  [D]efend   [M] cast   [Enter] dismiss', screen, 0, screen.h - 8, dim);
	}

	public inline function pixelToCell(px:Int, py:Int):Cell {
		// Math.floor so clicks just above/left of the grid go negative instead of clamping to 0.
		return {x: Math.floor((px - ORIGIN_X) / BattleGrid.CELL), y: Math.floor((py - ORIGIN_Y) / BattleGrid.CELL)};
	}
}
