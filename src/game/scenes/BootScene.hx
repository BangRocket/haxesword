package game.scenes;

import engine.gfx.Screen;
import game.InputHandler;
import game.Scene;
import game.SceneTransition;
import game.campaign.MissionAdapter;
import game.campaign.MissionResult;
import game.campaign.Missions;
import game.campaign.missions.Mission01;
import game.combat.BattleScene;
import game.combat.Side;
import game.render.BattleRenderer;

class BootScene implements Scene {
	var battle:BattleScene;
	var missionId:String;
	var attackerInitialStacks:Int;
	var pendingTransition:SceneTransition = SceneTransition.None;
	var resolvedDismissed:Bool = false;

	public function new() {
		Missions.init();
		var def = Mission01.get();
		var state = def.build();
		var setup = MissionAdapter.setup(state);

		battle = new BattleScene(setup.request);
		battle.isAttackerAI = setup.attackerIsAi;
		battle.isDefenderAI = setup.defenderIsAi;
		missionId = state.missionId;
		attackerInitialStacks = setup.request.attacker.stacks.length;
	}

	public function tick(input:InputHandler):Void {
		if (pendingTransition != SceneTransition.None) return;
		if (battle == null) return;

		battle.tickCamera(input.mouseX, input.mouseY);
		var hover = battle.pixelToCell(input.mouseX, input.mouseY);
		battle.setHover(hover.x, hover.y);

		var endTurnButtonClicked = input.leftClick.clicked
			&& BattleRenderer.hitTestEndTurnButton(battle, input.mouseX, input.mouseY);

		if (battle.isResolved()) {
			var autoDismiss = battle.isAttackerAI;
			if (autoDismiss || input.endTurn.clicked || endTurnButtonClicked) {
				var result = battle.buildResult();
				pendingTransition = SceneTransition.ToResult(toMissionResult(result));
				resolvedDismissed = true;
				return;
			}
			// Even when waiting for player to dismiss, keep ticking so animations finish.
			battle.tick();
			return;
		}

		if (input.rightClick.clicked) battle.cancelPreview();

		if (input.leftClick.clicked && !endTurnButtonClicked) {
			var menuIdx = BattleRenderer.hitTestActionMenu(battle, input.mouseX, input.mouseY);
			if (menuIdx >= 0) {
				battle.pickActionMenu(menuIdx);
			} else {
				var click = battle.pixelToCell(input.mouseX, input.mouseY);
				battle.commitClick(click.x, click.y);
			}
		}
		if (input.combatSpell.clicked) battle.toggleSpellMode();
		if (input.combatEndTurn.clicked || endTurnButtonClicked) battle.endSideTurn();

		battle.tick();
	}

	public function render(screen:Screen, input:InputHandler):Void {
		if (battle == null) return;
		BattleRenderer.render(battle, screen, input.mouseX, input.mouseY);
	}

	public function getTransition():SceneTransition {
		return pendingTransition;
	}

	public function dispose():Void {
		battle = null;
	}

	function toMissionResult(r:game.combat.CombatResult):MissionResult {
		var won = (r.winner == Side.Attacker);
		var stacksSurviving = r.attackerSurvivors.stacks.length;
		var unitsLost = attackerInitialStacks - stacksSurviving;
		if (unitsLost < 0) unitsLost = 0;
		// Phase 1 doesn't track elapsed turns from the battle; placeholder.
		var turnsTaken = 1;
		return new MissionResult(missionId, won, turnsTaken, unitsLost);
	}
}
