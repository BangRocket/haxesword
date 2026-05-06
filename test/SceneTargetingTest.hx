import game.combat.Army;
import game.combat.BattleScene;
import game.combat.BattleScene.ActionMenuItem;
import game.combat.CombatRequest;
import game.combat.CreatureStack;
import game.combat.Creatures;
import game.combat.BattlePhase;
import game.exploration.MapTile.TerrainType;

class SceneTargetingTest {
	static function main():Void {
		testIndirectRangeCellOpensStationaryFireOptions();
		testClickingSelectedIndirectUnitOpensStationaryFireOptions();
		trace("SceneTargetingTest: PASS");
	}

	static function testIndirectRangeCellOpensStationaryFireOptions():Void {
		var scene = catapultScene();
		scene.commitClick(2, 2);
		scene.commitClick(4, 2);

		assertMovePreviewAt(scene, 2, 2, "range-cell click should keep Catapult stationary");
		assertFirstActionIsAttack(scene, "range-cell click should offer ranged attack");
	}

	static function testClickingSelectedIndirectUnitOpensStationaryFireOptions():Void {
		var scene = catapultScene();
		scene.commitClick(2, 2);
		scene.commitClick(2, 2);

		assertMovePreviewAt(scene, 2, 2, "clicking selected Catapult should open current-tile menu");
		assertFirstActionIsAttack(scene, "selected-unit click should offer ranged attack");
	}

	static function catapultScene():BattleScene {
		Creatures.init();
		var scene = new BattleScene(new CombatRequest(
			new Army([new CreatureStack(Creatures.ARCHER, 1)]),
			new Army([new CreatureStack(Creatures.GOBLIN, 1)]),
			TerrainType.Grass
		));
		var catapult = scene.units[0];
		var target = scene.units[1];
		scene.grid.moveUnit(catapult, 2, 2, 0);
		scene.grid.moveUnit(target, 5, 2, 1);
		return scene;
	}

	static function assertMovePreviewAt(scene:BattleScene, expectedX:Int, expectedY:Int, label:String):Void {
		switch (scene.phase) {
			case MovePreview(_, dx, dy, _):
				if (dx != expectedX || dy != expectedY) {
					throw '$label: expected preview at ($expectedX,$expectedY), got ($dx,$dy)';
				}
			default:
				throw '$label: expected MovePreview, got ${scene.phase}';
		}
	}

	static function assertFirstActionIsAttack(scene:BattleScene, label:String):Void {
		if (scene.actionMenu.length == 0) throw '$label: action menu was empty';
		switch (scene.actionMenu[0]) {
			case AttackTarget(_):
			default:
				throw '$label: first action was ${scene.actionMenu[0]}';
		}
	}
}
