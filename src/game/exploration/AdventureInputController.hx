package game.exploration;

import game.InputHandler;
import game.Layout;
import game.render.AdventureRenderer;
import game.level.tile.TerrainSprites;

/**
 * Translates raw mouse input into adventure-world actions: path preview,
 * path commit, and pending-path cancellation.
 */
class AdventureInputController {
	public var lastClickedTile:{ tx:Int, ty:Int, map:Int } = null;

	public function new() {}

	public function tick(input:InputHandler, hero:Hero, world:World, activeMapIndex:Int, camX:Int, camY:Int):Void {
		if (input.rightClick.clicked) {
			hero.pendingPath = null;
			hero.pendingTarget = null;
		}
		if (input.leftClick.clicked) {
			handleLeftClick(input, hero, world, activeMapIndex, camX, camY);
		}
	}

	function handleLeftClick(input:InputHandler, hero:Hero, world:World, activeMapIndex:Int, camX:Int, camY:Int):Void {
		// Reject clicks outside the play area; chrome panels handle their own clicks.
		if (input.mouseX < Layout.PLAY_X || input.mouseX >= Layout.PLAY_X + Layout.PLAY_W) return;
		if (input.mouseY < Layout.PLAY_Y || input.mouseY >= Layout.PLAY_Y + Layout.PLAY_H) return;
		var t = input.screenToTile(AdventureRenderer.camOffsetX(camX), AdventureRenderer.camOffsetY(camY), TerrainSprites.tileW);
		lastClickedTile = { tx: t.tx, ty: t.ty, map: activeMapIndex };

		var dest = world.maps[activeMapIndex];
		if (!dest.inBounds(t.tx, t.ty)) return;
		if (!dest.mapTile(t.tx, t.ty).passable) return;

		// Click again on the same target → commit.
		if (hero.pendingTarget != null
			&& hero.pendingTarget.map == activeMapIndex
			&& hero.pendingTarget.x == t.tx
			&& hero.pendingTarget.y == t.ty
			&& hero.pendingPath != null && hero.pendingPath.length > 0) {
			hero.committedPath = hero.pendingPath;
			hero.pathStep = 0;
			hero.pendingPath = null;
			hero.pendingTarget = null;
			return;
		}

		// First click — compute path, render preview.
		var path = Pathfinder.find(world, hero,
			{map: hero.mapIdx, x: hero.x, y: hero.y},
			{map: activeMapIndex, x: t.tx, y: t.ty});
		if (path == null || path.length == 0) {
			hero.pendingPath = null;
			hero.pendingTarget = null;
			return;
		}
		hero.pendingPath = path;
		hero.pendingTarget = {map: activeMapIndex, x: t.tx, y: t.ty};
	}
}
