package game.render;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.gfx.SpriteRegistry;
import engine.level.tile.Tile;
import game.combat.BattleScene.ActionMenuItem;
import game.combat.BattleGrid;
import game.combat.BattleScene;
import game.combat.BattleUnit;
import game.combat.Side;
import game.combat.Spells;
import game.render.MovementArrowRenderer;

/**
 * Advance Wars-flavored combat presentation:
 *  - Tinted-grass cells under the active unit's reachable / attackable
 *    overlays (only shown when a unit is selected).
 *  - Spent units render dim so the player sees who's already acted.
 *  - During MovePreview a yellow ring marks the destination cell and a
 *    text action menu floats near the unit; left-click a row to commit,
 *    right-click anywhere to cancel.
 */
class BattleRenderer {
	static var boundRegistry:SpriteRegistry = null;
	static var cursorSelected:SpriteId = SpriteId.NONE;
	static var movementGrid:SpriteId = SpriteId.NONE;

	public static function render(scene:BattleScene, screen:Screen, mouseX:Int = -1, mouseY:Int = -1):Void {
		bindSprites(screen);
		var grassId = Tile.grass.spriteId;
		var bgCol     = Color.get(0, 232, 232, 232);
		var blueCol   = Color.get(0, 224, 234, 244);
		var orangeCol = Color.get(0, 542, 543, 532);
		var redCol    = Color.get(0, 522, 521, 511);
		var hoverCol  = Color.get(0, 555, 555, 555);
		var previewCol = Color.get(0, 553, 553, 542);

		var grid = scene.grid;
		var previewDestX = -1, previewDestY = -1;
		switch (scene.phase) {
			case MovePreview(_, dx, dy, _): previewDestX = dx; previewDestY = dy;
			default:
		}

		for (y in 0...BattleGrid.H) {
			for (x in 0...BattleGrid.W) {
				var col = bgCol;
				var idx = grid.cellIndex(x, y);
				if (scene.activeOverlay != null && scene.selectedUnit != null) {
					if      (scene.activeOverlay.attackableFromHere[idx]) col = redCol;
					else if (scene.activeOverlay.attackableFromMove[idx]) col = orangeCol;
					else if (scene.activeOverlay.attackRangeFromHere[idx]) col = redCol;
					else if (scene.activeOverlay.attackRangeAfterMove[idx]) col = orangeCol;
					else if (scene.activeOverlay.reachable[idx])          col = blueCol;
				}
				if (x == previewDestX && y == previewDestY) col = previewCol;
				if (x == scene.hoverCell.x && y == scene.hoverCell.y) col = hoverCol;
				TileFill.fill(screen,
					BattleScene.ORIGIN_X + x * BattleGrid.CELL,
					BattleScene.ORIGIN_Y + y * BattleGrid.CELL,
					BattleGrid.CELL, BattleGrid.CELL,
					grassId, col);
			}
		}
		renderMovementGrid(scene, screen);
		renderMovementArrows(scene, screen);
		renderAIMovementArrows(scene, screen);

		// Units.
		for (u in scene.units) {
			if (!u.isAlive()) continue;
			if (isSlidingUnit(scene, u)) continue;
			renderUnit(scene, screen, u,
				BattleScene.ORIGIN_X + u.x * BattleGrid.CELL,
				BattleScene.ORIGIN_Y + u.y * BattleGrid.CELL);
		}
		renderSlidingUnit(scene, screen);

		// Selected-unit highlight.
		if (scene.selectedUnit != null) {
			var hi = Color.get(-1, 555, 550, 530);
			screen.renderSpriteColored(
				BattleScene.ORIGIN_X + scene.selectedUnit.x * BattleGrid.CELL,
				BattleScene.ORIGIN_Y + scene.selectedUnit.y * BattleGrid.CELL,
				cursorSelected, hi, 0);
		}

		var col    = Color.get(0, 555, 555, 555);
		var dim    = Color.get(0, 333, 333, 333);
		var youCol = Color.get(0, 252, 252, 252);
		var aiCol  = Color.get(0, 522, 522, 522);
		var phaseLabel = switch (scene.phase) {
			case SideTurn(side):
				'${side == Attacker ? "Attacker" : "Defender"} turn'
				+ (scene.selectedUnit != null
					? '  -  ${scene.selectedUnit.tacticalName()} ${scene.selectedUnit.visualHp()}HP selected'
					: "");
			case MovePreview(unit, dx, dy, _):
				'${unit.tacticalName()} -> (${dx},${dy})  pick action';
			case ResolvingAction(_): "...resolving";
			case Resolved(w): w == Attacker ? "ATTACKER WINS - Enter to dismiss" : "DEFENDER WINS - Enter to dismiss";
			case Deploying: "deploying...";
		};
		Font.draw('Round ${scene.roundNumber}   $phaseLabel', screen, 0, 0, col);
		Font.draw(scene.lastResolutionLog, screen, 0, 8, dim);

		// Banner.
		switch (scene.phase) {
			case SideTurn(side):
				if (scene.isAISide(side)) Font.draw('AI TURN - please wait', screen, BattleScene.ORIGIN_X, BattleScene.ORIGIN_Y - 8, aiCol);
				else                     Font.draw('YOUR TURN - click a unit, then a cell. [E] end turn.', screen, BattleScene.ORIGIN_X, BattleScene.ORIGIN_Y - 8, youCol);
			case MovePreview(_, _, _, _):
				Font.draw('Pick an action  -  right-click cancels', screen, BattleScene.ORIGIN_X, BattleScene.ORIGIN_Y - 8, youCol);
			default:
		}

		// Hover damage forecast (only meaningful when a unit is selected).
		switch (scene.phase) {
			case SideTurn(side) if (!scene.isAISide(side)):
				if (scene.selectedUnit != null && grid.inBounds(scene.hoverCell.x, scene.hoverCell.y)) {
					var f = scene.previewAction(scene.hoverCell.x, scene.hoverCell.y);
					if (f != null) {
						Font.draw('Dmg ${f.minDamage}-${f.maxDamage}HP  Target ${f.defenderHpAfterMax}-${f.defenderHpAfterMin}HP (avg ${f.defenderHpAfterMid})',
							screen, 0, screen.h - 32, col);
						if (f.willTriggerRetaliation) {
							Font.draw('Counter ${f.counterMinDamage}-${f.counterMaxDamage}HP  Attacker ${f.attackerHpAfterCounterMax}-${f.attackerHpAfterCounterMin}HP',
								screen, 0, screen.h - 24, dim);
						}
					}
				}
			default:
		}

		// Spell HUD (active when it's the human side's turn).
		switch (scene.phase) {
			case SideTurn(side) if (!scene.isAISide(side)):
				var hero = side == Attacker ? scene.attackerHero : scene.defenderHero;
				var mana = side == Attacker ? scene.attackerMana : scene.defenderMana;
				var alreadyCast = side == Attacker ? scene.attackerCastThisRound : scene.defenderCastThisRound;
				if (hero != null) {
					var label = scene.spellMode
						? '[SPELL MODE] click an enemy   M cancel'
						: alreadyCast
							? 'Mana ${mana}   (already cast this round)'
							: 'Mana ${mana}/${hero.knowledge * 10}   [M] Magic Arrow (${Spells.MAGIC_ARROW.manaCost} mana, ${hero.spellPower * Spells.MAGIC_ARROW.basePower} dmg)';
					var spellCol = scene.spellMode
						? Color.get(0, 525, 525, 525)
						: alreadyCast || mana < Spells.MAGIC_ARROW.manaCost ? dim : col;
					Font.draw(label, screen, 0, 16, spellCol);
				}
			default:
		}

		// Action menu — drawn near the unit's preview destination.
		switch (scene.phase) {
			case MovePreview(unit, dx, dy, _):
				renderActionMenu(scene, screen, dx, dy, mouseX, mouseY);
			default:
		}

		Font.draw('[click] select/preview   [right-click] cancel   [M] cast   [E] end turn   [Enter] dismiss', screen, 0, screen.h - 8, dim);
	}

	static function bindSprites(screen:Screen):Void {
		var registry = screen.spriteRegistry;
		if (registry == null || registry == boundRegistry) return;
		boundRegistry = registry;
		cursorSelected = registry.get("CURSOR_SELECTED");
		movementGrid = registry.get("MOVEMENT_GRID");
	}

	static function renderMovementGrid(scene:BattleScene, screen:Screen):Void {
		if (scene.selectedUnit == null || scene.activeOverlay == null) return;
		var col = Color.get(-1, 330, 440, 550);
		for (idx in 0...scene.activeOverlay.reachable.length) {
			if (!scene.activeOverlay.reachable[idx]) continue;
			var x = idx % BattleGrid.W;
			var y = Std.int(idx / BattleGrid.W);
			screen.renderSpriteColored(
				BattleScene.ORIGIN_X + x * BattleGrid.CELL,
				BattleScene.ORIGIN_Y + y * BattleGrid.CELL,
				movementGrid, col, 0);
		}
	}

	static function renderMovementArrows(scene:BattleScene, screen:Screen):Void {
		if (scene.selectedUnit == null || scene.activeOverlay == null) return;
		var target = movementPathTarget(scene);
		if (target < 0) return;
		var path = [];
		var idx = target;
		while (idx >= 0) {
			var prev = scene.activeOverlay.predecessor[idx];
			if (prev < 0) break;
			path.unshift({idx: idx, prev: prev});
			idx = prev;
		}
		var col = Color.get(-1, 550, 550, 552);
		for (i in 0...path.length) {
			var step = path[i];
			var idx = step.idx;
			var prev = step.prev;
			var x = idx % BattleGrid.W;
			var y = Std.int(idx / BattleGrid.W);
			var px = prev % BattleGrid.W;
			var py = Std.int(prev / BattleGrid.W);
			MovementArrowRenderer.renderInCell(screen,
				BattleScene.ORIGIN_X + x * BattleGrid.CELL,
				BattleScene.ORIGIN_Y + y * BattleGrid.CELL,
				BattleGrid.CELL, BattleGrid.CELL,
				x - px, y - py,
				col, i < path.length - 1);
		}
	}

	static function renderAIMovementArrows(scene:BattleScene, screen:Screen):Void {
		if (scene.aiMovePreviewPath == null || scene.aiMovePreviewPath.length == 0) return;
		var unit = resolvingUnit(scene);
		if (unit == null) return;
		var col = Color.get(-1, 522, 511, 500);
		var prevX = unit.x;
		var prevY = unit.y;
		for (i in 0...scene.aiMovePreviewPath.length) {
			var step = scene.aiMovePreviewPath[i];
			MovementArrowRenderer.renderInCell(screen,
				BattleScene.ORIGIN_X + step.x * BattleGrid.CELL,
				BattleScene.ORIGIN_Y + step.y * BattleGrid.CELL,
				BattleGrid.CELL, BattleGrid.CELL,
				step.x - prevX, step.y - prevY,
				col, i < scene.aiMovePreviewPath.length - 1);
			prevX = step.x;
			prevY = step.y;
		}
	}

	static function renderSlidingUnit(scene:BattleScene, screen:Screen):Void {
		var unit = movingUnit(scene);
		if (unit == null || !unit.isAlive()) return;
		var pos = slidingCell(scene, unit);
		if (pos == null) return;
		renderUnit(scene, screen, unit,
			BattleScene.ORIGIN_X + Std.int(Math.round(pos.x * BattleGrid.CELL)),
			BattleScene.ORIGIN_Y + Std.int(Math.round(pos.y * BattleGrid.CELL)));
	}

	static function renderUnit(scene:BattleScene, screen:Screen, u:BattleUnit, px:Int, py:Int):Void {
		var letter = u.tacticalName().charAt(0);
		var brightAttacker = Color.get(-1, 145, 145, 145);
		var brightDefender = Color.get(-1, 511, 511, 511);
		var spentAttacker  = Color.get(-1, 122, 122, 122);
		var spentDefender  = Color.get(-1, 311, 311, 311);
		var col = u.side == Attacker
			? (scene.isSpent(u) ? spentAttacker : brightAttacker)
			: (scene.isSpent(u) ? spentDefender : brightDefender);
		Font.draw(letter, screen, px + 4, py + 1, col);
		Font.draw('${u.visualHp()}', screen, px, py + 9, col);
	}

	static inline function isSlidingUnit(scene:BattleScene, u:BattleUnit):Bool {
		var moving = movingUnit(scene);
		return moving != null && moving == u && slidingPath(scene).length > 0;
	}

	static function slidingCell(scene:BattleScene, unit:BattleUnit):Null<{x:Float, y:Float}> {
		var path = slidingPath(scene);
		if (path.length == 0) return null;
		var p = (BattleScene.ANIM_TICKS - scene.animTimer) / BattleScene.ANIM_TICKS;
		if (p < 0) p = 0;
		if (p > 1) p = 1;
		p = p * p * (3 - 2 * p);
		var travel = p * path.length;
		var segment = Std.int(Math.floor(travel));
		if (segment >= path.length) segment = path.length - 1;
		var local = travel - segment;
		var fromX:Float = segment == 0 ? unit.x : path[segment - 1].x;
		var fromY:Float = segment == 0 ? unit.y : path[segment - 1].y;
		var to = path[segment];
		return {
			x: fromX + (to.x - fromX) * local,
			y: fromY + (to.y - fromY) * local
		};
	}

	static function movingUnit(scene:BattleScene):BattleUnit {
		return switch (scene.phase) {
			case ResolvingAction(action):
				switch (action) {
					case Move(unit, path), MoveAndAttack(unit, path, _), MoveAndDefend(unit, path):
						path.length > 0 ? unit : null;
					default:
						null;
				}
			default:
				null;
		}
	}

	static function slidingPath(scene:BattleScene):Array<game.combat.Cell> {
		switch (scene.phase) {
			case ResolvingAction(action):
				switch (action) {
					case Move(unit, path), MoveAndAttack(unit, path, _), MoveAndDefend(unit, path):
						if (scene.isAISide(unit.side) && scene.aiMovePreviewPath != null && scene.aiMovePreviewPath.length > 0) {
							return scene.aiMovePreviewPath;
						}
						return path;
					default:
				}
			default:
		}
		return [];
	}

	static function resolvingUnit(scene:BattleScene):BattleUnit {
		return switch (scene.phase) {
			case ResolvingAction(action):
				switch (action) {
					case Move(unit, _), MoveAndAttack(unit, _, _), MoveAndDefend(unit, _), Shoot(unit, _), Wait(unit), Defend(unit):
						unit;
				}
			default:
				null;
		}
	}

	static function movementPathTarget(scene:BattleScene):Int {
		if (scene.selectedUnit == null || scene.activeOverlay == null) return -1;
		switch (scene.phase) {
			case MovePreview(_, dx, dy, _):
				if (!scene.grid.inBounds(dx, dy)) return -1;
				var idx = scene.grid.cellIndex(dx, dy);
				return scene.activeOverlay.reachable[idx] ? idx : -1;
			case SideTurn(side) if (!scene.isAISide(side)):
				if (!scene.grid.inBounds(scene.hoverCell.x, scene.hoverCell.y)) return -1;
				var idx = scene.grid.cellIndex(scene.hoverCell.x, scene.hoverCell.y);
				if (scene.activeOverlay.reachable[idx]) return idx;
				if (scene.activeOverlay.attackableFromMove[idx]) return scene.activeOverlay.optimalApproachCell[idx];
				return -1;
			default:
				return -1;
		}
	}

	public static inline var MENU_ROW_H = 10;

	public static function actionMenuOrigin(scene:BattleScene):{x:Int, y:Int} {
		switch (scene.phase) {
			case MovePreview(_, dx, dy, _):
				var ax = BattleScene.ORIGIN_X + (dx + 1) * BattleGrid.CELL + 2;
				var ay = BattleScene.ORIGIN_Y + dy * BattleGrid.CELL;
				if (ax + 80 > 320) ax = BattleScene.ORIGIN_X + dx * BattleGrid.CELL - 88;
				if (ay + scene.actionMenu.length * MENU_ROW_H > 240) ay = 240 - scene.actionMenu.length * MENU_ROW_H - 8;
				if (ay < 0) ay = 0;
				return {x: ax, y: ay};
			default:
				return {x: 0, y: 0};
		}
	}

	static function renderActionMenu(scene:BattleScene, screen:Screen, dx:Int, dy:Int, mouseX:Int, mouseY:Int):Void {
		var origin = actionMenuOrigin(scene);
		var col = Color.get(0, 555, 555, 555);
		var hi  = Color.get(0, 252, 252, 252);
		var dim = Color.get(0, 333, 333, 333);
		var hoverIdx = hitTestActionMenu(scene, mouseX, mouseY);
		// Background tint.
		var bgGrass = Tile.grass.spriteId;
		var bgCol = Color.get(0, 110, 110, 110);
		var w = 80;
		var rows = scene.actionMenu.length;
		TileFill.fill(screen, origin.x, origin.y, w, rows * MENU_ROW_H, bgGrass, bgCol);
		for (i in 0...rows) {
			var label = labelFor(scene.actionMenu[i]);
			var rowCol = (i == hoverIdx) ? hi : col;
			Font.draw((i == hoverIdx ? "> " : "  ") + label, screen, origin.x, origin.y + i * MENU_ROW_H + 1, rowCol);
		}
	}

	public static function hitTestActionMenu(scene:BattleScene, mouseX:Int, mouseY:Int):Int {
		switch (scene.phase) {
			case MovePreview(_, _, _, _):
				var origin = actionMenuOrigin(scene);
				if (mouseX < origin.x || mouseX > origin.x + 80) return -1;
				var rel = mouseY - origin.y;
				if (rel < 0) return -1;
				var idx = Std.int(rel / MENU_ROW_H);
				if (idx < 0 || idx >= scene.actionMenu.length) return -1;
				return idx;
			default:
				return -1;
		}
	}

	static function labelFor(item:ActionMenuItem):String {
		return switch (item) {
			case AttackTarget(t): 'Attack ${t.tacticalName()}';
			case WaitHere:        "Wait";
			case DefendHere:      "Defend (+def)";
			case CancelPreview:   "Cancel";
		};
	}
}
