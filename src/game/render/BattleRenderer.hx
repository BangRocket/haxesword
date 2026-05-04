package game.render;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import engine.level.tile.Tile;
import strategy.combat.BattleGrid;
import strategy.combat.BattleScene;
import strategy.combat.Side;
import strategy.combat.Spells;

/**
 * Phase 17: pulled out of BattleScene so combat state stays in
 * strategy.combat and presentation stays in game.render.
 */
class BattleRenderer {
	public static function render(scene:BattleScene, screen:Screen):Void {
		var grassId = Tile.grass.spriteId;
		var bgCol     = Color.get(0, 232, 232, 232);
		var blueCol   = Color.get(0, 224, 234, 244);
		var orangeCol = Color.get(0, 542, 543, 532);
		var redCol    = Color.get(0, 522, 521, 511);
		var hoverCol  = Color.get(0, 555, 555, 555);

		var grid = scene.grid;
		for (y in 0...BattleGrid.H) {
			for (x in 0...BattleGrid.W) {
				var col = bgCol;
				var idx = grid.cellIndex(x, y);
				if (scene.activeOverlay != null) {
					if      (scene.activeOverlay.attackableFromHere[idx]) col = redCol;
					else if (scene.activeOverlay.attackableFromMove[idx]) col = orangeCol;
					else if (scene.activeOverlay.reachable[idx])          col = blueCol;
				}
				if (x == scene.hoverCell.x && y == scene.hoverCell.y) col = hoverCol;
				for (qy in 0...2) for (qx in 0...2) {
					screen.renderSpriteColored(
						BattleScene.ORIGIN_X + x * BattleGrid.CELL + qx * 8,
						BattleScene.ORIGIN_Y + y * BattleGrid.CELL + qy * 8,
						grassId, col, 0);
				}
			}
		}

		// Units.
		for (u in scene.units) {
			if (!u.isAlive()) continue;
			var letter = u.creature.name.charAt(0);
			var col = u.side == Attacker
				? Color.get(-1, 145, 145, 145)
				: Color.get(-1, 511, 511, 511);
			var px = BattleScene.ORIGIN_X + u.x * BattleGrid.CELL;
			var py = BattleScene.ORIGIN_Y + u.y * BattleGrid.CELL;
			Font.draw(letter, screen, px + 4, py + 1, col);
			Font.draw('${u.count}', screen, px, py + 9, col);
		}

		// Active-unit highlight cursor.
		switch (scene.phase) {
			case AwaitingAction(u):
				var hi = Color.get(-1, 555, 550, 530);
				Font.draw(">", screen,
					BattleScene.ORIGIN_X + u.x * BattleGrid.CELL - 6,
					BattleScene.ORIGIN_Y + u.y * BattleGrid.CELL + 4, hi);
			default:
		}

		var col    = Color.get(0, 555, 555, 555);
		var dim    = Color.get(0, 333, 333, 333);
		var youCol = Color.get(0, 252, 252, 252);
		var aiCol  = Color.get(0, 522, 522, 522);
		var phaseLabel = switch (scene.phase) {
			case AwaitingAction(u): '${u.creature.name} (${u.side == Attacker ? "Atk" : "Def"})  spd ${u.creature.speed}  shots ${u.shotsLeft}';
			case ResolvingAction(_): "...resolving";
			case Resolved(w): w == Attacker ? "ATTACKER WINS - Enter to dismiss" : "DEFENDER WINS - Enter to dismiss";
			case Deploying: "deploying...";
		};
		Font.draw('Round ${scene.initiative.roundNumber}   $phaseLabel', screen, 0, 0, col);
		Font.draw(scene.lastResolutionLog, screen, 0, 8, dim);

		// Whose-turn banner.
		switch (scene.phase) {
			case AwaitingAction(u):
				if (scene.isAI(u)) Font.draw('AI TURN - please wait', screen, BattleScene.ORIGIN_X, BattleScene.ORIGIN_Y - 8, aiCol);
				else               Font.draw('YOUR TURN - click blue to move, orange/red to strike', screen, BattleScene.ORIGIN_X, BattleScene.ORIGIN_Y - 8, youCol);
			default:
		}

		// Forecast tooltip near bottom.
		switch (scene.phase) {
			case AwaitingAction(unit) if (!scene.isAI(unit)):
				if (grid.inBounds(scene.hoverCell.x, scene.hoverCell.y)) {
					var f = scene.previewAction(scene.hoverCell.x, scene.hoverCell.y);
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

		// Spell HUD.
		switch (scene.phase) {
			case AwaitingAction(unit) if (!scene.isAI(unit)):
				var hero = unit.side == Attacker ? scene.attackerHero : scene.defenderHero;
				var mana = unit.side == Attacker ? scene.attackerMana : scene.defenderMana;
				var alreadyCast = unit.side == Attacker ? scene.attackerCastThisRound : scene.defenderCastThisRound;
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

		Font.draw('[click] act   [W]ait  [D]efend   [M] cast   [Enter] dismiss', screen, 0, screen.h - 8, dim);
	}
}
