package game.render;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import game.exploration.Hero;
import game.exploration.MapObject;
import game.exploration.Mine;
import game.exploration.ResourcePile;
import game.exploration.Town;
import game.exploration.WanderingStack;
import game.exploration.Faction;
import game.level.tile.TerrainSprites;

/**
 * Single dispatch from a MapObject to its on-map presentation. Keeps
 * presentation concerns out of the strategy state classes.
 */
class MapObjectRenderer {
	// Hero body is composed from a 2x2 grid of 8x8 atlas sprites; bound
	// once at boot (Game.init).
	public static var heroBodyTL:SpriteId = SpriteId.NONE;
	public static var heroBodyTR:SpriteId = SpriteId.NONE;
	public static var heroBodyBL:SpriteId = SpriteId.NONE;
	public static var heroBodyBR:SpriteId = SpriteId.NONE;

	public static function render(o:MapObject, screen:Screen, camX:Int, camY:Int):Void {
		if (Std.isOfType(o, Hero))           renderHero(cast o, screen, camX, camY);
		else if (Std.isOfType(o, Town))      renderTown(cast o, screen, camX, camY);
		else if (Std.isOfType(o, Mine))      renderMine(cast o, screen, camX, camY);
		else if (Std.isOfType(o, ResourcePile)) renderPile(cast o, screen, camX, camY);
		else if (Std.isOfType(o, WanderingStack)) renderStack(cast o, screen, camX, camY);
	}

	static function renderHero(h:Hero, screen:Screen, camX:Int, camY:Int):Void {
		var color = Color.get(-1, 100, 220, 532);
		var px = Std.int(h.pixelX()) - camX - Std.int(TerrainSprites.partW / 2);
		var py = Std.int(h.pixelY()) - camY - Std.int(TerrainSprites.partH / 2);
		screen.renderSpriteColored(px,     py,     heroBodyTL, color, 0);
		screen.renderSpriteColored(px + TerrainSprites.partW, py,     heroBodyTR, color, 0);
		screen.renderSpriteColored(px,     py + TerrainSprites.partH, heroBodyBL, color, 0);
		screen.renderSpriteColored(px + TerrainSprites.partW, py + TerrainSprites.partH, heroBodyBR, color, 0);
	}

	static function renderTown(t:Town, screen:Screen, camX:Int, camY:Int):Void {
		var unclaimedCol = Color.get(-1, 555, 555, 444);
		var ownedCol     = Color.get(-1, 252, 252, 252);
		var enemyCol     = Color.get(-1, 511, 511, 511);
		var col = t.owner < 0 ? unclaimedCol : (t.owner == 0 ? ownedCol : enemyCol);
		var px = t.x * TerrainSprites.tileW - camX;
		var py = t.y * TerrainSprites.tileH - camY;
		Font.draw("T", screen, px + Std.int(TerrainSprites.partW / 2), py + 1, col);
		Font.draw(t.name.charAt(0), screen, px + Std.int(TerrainSprites.partW / 2), py + TerrainSprites.partH + 1, col);
	}

	static function renderMine(m:Mine, screen:Screen, camX:Int, camY:Int):Void {
		var ownedCol     = Color.get(-1, 252, 252, 252);
		var unclaimedCol = Color.get(-1, 555, 555, 444);
		var enemyCol     = Color.get(-1, 511, 511, 511);
		var col = m.owner < 0 ? unclaimedCol : (m.owner == 0 ? ownedCol : enemyCol);
		var px = m.x * TerrainSprites.tileW - camX;
		var py = m.y * TerrainSprites.tileH - camY;
		Font.draw(m.kind.letter(), screen, px + Std.int(TerrainSprites.partW / 2), py + 1, col);
		Font.draw("M", screen, px + Std.int(TerrainSprites.partW / 2), py + TerrainSprites.partH + 1, col);
	}

	static function renderPile(p:ResourcePile, screen:Screen, camX:Int, camY:Int):Void {
		var col = Color.get(-1, 553, 553, 552);
		var px = p.x * TerrainSprites.tileW - camX;
		var py = p.y * TerrainSprites.tileH - camY;
		Font.draw(p.kind.letter(), screen, px + Std.int(TerrainSprites.partW / 2), py + 1, col);
		Font.draw('${p.amount}', screen, px, py + TerrainSprites.partH + 1, col);
	}

	static function renderStack(s:WanderingStack, screen:Screen, camX:Int, camY:Int):Void {
		var col = Color.get(-1, 511, 511, 511);
		var px = s.x * TerrainSprites.tileW - camX;
		var py = s.y * TerrainSprites.tileH - camY;
		if (s.army.stacks.length > 0) {
			var st = s.army.stacks[0];
			Font.draw(st.creature.name.charAt(0), screen, px + Std.int(TerrainSprites.partW / 2), py + 1, col);
			Font.draw('${st.count}', screen, px, py + TerrainSprites.partH + 1, col);
		}
	}
}
