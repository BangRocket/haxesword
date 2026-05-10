package game.render;

import engine.gfx.ChromeText;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.GpuRenderer;
import engine.gfx.Screen;
import engine.gfx.SpriteRegistry;
import engine.level.tile.Tile;
import game.Chrome;
import game.InputHandler;
import game.Layout;
import game.combat.Army;
import game.core.GameState;
import game.core.Phase;
import game.core.Resources;
import game.exploration.AdventureMap;
import game.exploration.Fog;
import game.exploration.Hero;
import game.exploration.HeroMovementController;
import game.exploration.MapObject;
import game.exploration.MapTile.TerrainType;
import game.exploration.Mine;
import game.exploration.ResourcePile;
import game.exploration.Town;
import game.exploration.WanderingStack;
import game.level.tile.TerrainPalette;
import game.level.tile.TerrainSprites;

/**
 * Renders the adventure-mode view: world map, chrome HUD, minimap,
 * fog, path preview, hover tooltips, debug overlay, and end screen.
 */
class AdventureRenderer {
	public var gameState:GameState;
	public var hero:Hero;
	public var heroMover:HeroMovementController;
	public var spriteRegistry:SpriteRegistry;
	public var gpuRenderer:GpuRenderer;

	public function new(gameState:GameState, hero:Hero, heroMover:HeroMovementController, spriteRegistry:SpriteRegistry, gpuRenderer:GpuRenderer) {
		this.gameState = gameState;
		this.hero = hero;
		this.heroMover = heroMover;
		this.spriteRegistry = spriteRegistry;
		this.gpuRenderer = gpuRenderer;
	}

	public function render(
		screen:Screen,
		input:InputHandler,
		camX:Int, camY:Int,
		activeMapIndex:Int,
		fogEnabled:Bool,
		debugOverlay:Bool,
		lastCombatLog:String,
		lastClickedTile:{ tx:Int, ty:Int, map:Int },
		gameWinner:game.core.Player
	):Void {
		if (gameWinner != null) {
			screen.clear(0xFF101418);
			renderEndScreen(screen, gameWinner);
			return;
		}

		screen.clear(Chrome.BG_DARK);
		var world = gameState.world;
		world.maps[activeMapIndex].renderBackground(screen, camX, camY,
			TerrainSprites.tileW, TerrainSprites.tileH,
			Layout.PLAY_X, Layout.PLAY_Y, Layout.PLAY_W, Layout.PLAY_H);
		renderPathPreview(screen, camX, camY, activeMapIndex);
		renderMapObjects(screen, camX, camY, activeMapIndex, fogEnabled);
		renderFog(screen, camX, camY, activeMapIndex, fogEnabled);
		if (hero != null && activeMapIndex == hero.mapIdx) {
			MapObjectRenderer.render(hero, screen, camOffsetX(camX), camOffsetY(camY));
		}
		renderChromePanels(screen, activeMapIndex, lastCombatLog);
		renderMinimap(camX, camY, activeMapIndex, fogEnabled);
		renderHoverTooltip(screen, input, camX, camY, activeMapIndex, fogEnabled);
		if (debugOverlay) renderDebugOverlay(screen, input, camX, camY, activeMapIndex, lastClickedTile);
	}

	public static function updateCamera(world:game.exploration.World, hero:Hero, activeMapIndex:Int, camX:Int, camY:Int):{x:Int, y:Int} {
		if (world == null) return { x: 0, y: 0 };
		var m = world.maps[activeMapIndex];
		var targetX:Int;
		var targetY:Int;
		if (hero != null && activeMapIndex == hero.mapIdx) {
			targetX = Std.int(hero.pixelX()) - Std.int(Layout.PLAY_W / 2);
			targetY = Std.int(hero.pixelY()) - Std.int(Layout.PLAY_H / 2);
			var maxX = m.w * TerrainSprites.tileW - Layout.PLAY_W;
			var maxY = m.h * TerrainSprites.tileH - Layout.PLAY_H;
			if (maxX < 0) maxX = 0;
			if (maxY < 0) maxY = 0;
			if (targetX < 0) targetX = 0; else if (targetX > maxX) targetX = maxX;
			if (targetY < 0) targetY = 0; else if (targetY > maxY) targetY = maxY;
		} else {
			targetX = 0;
			targetY = 0;
		}
		var dx = targetX - camX;
		var dy = targetY - camY;
		if (dx * dx + dy * dy < 4) return { x: targetX, y: targetY };
		return { x: camX + Std.int(dx * 0.25), y: camY + Std.int(dy * 0.25) };
	}

	public static inline function camOffsetX(camX:Int):Int return camX - Layout.PLAY_X;
	public static inline function camOffsetY(camY:Int):Int return camY - Layout.PLAY_Y;

	// ------------------------------------------------------------------------
	// Chrome panels
	// ------------------------------------------------------------------------

	static inline function drawPanel(screen:Screen, x:Int, y:Int, w:Int, h:Int):Void Chrome.drawPanel(screen, x, y, w, h);
	static inline function drawBar(screen:Screen, x:Int, y:Int, w:Int, h:Int, fillPct:Float, fillCol:Int):Void
		Chrome.drawBar(screen, x, y, w, h, fillPct, fillCol);

	function renderChromePanels(screen:Screen, activeMapIndex:Int, lastCombatLog:String):Void {
		var spriteOrange = Color.get(0, 540, 320, 100);
		var T = ChromeText;
		var world = gameState.world;

		// Top resource bar with icons + day/month banner.
		Chrome.drawMenuPanel(screen, 0, 0, Layout.SCREEN_W, Layout.TOP_BAR_H);
		renderResourceBar(screen, gameState.currentPlayer().resources, T.BRIGHT);
		var cal = gameState.calendar();
		renderDayMonthBanner(screen, 8 + 7 * 50, (Layout.TOP_BAR_H - 16) >> 1, cal.day, cal.month(), T.BRIGHT);

		// Left hero panel.
		Chrome.drawMenuPanel(screen, 0, Layout.PLAY_Y, Layout.LEFT_PANEL_W, Layout.PLAY_H);
		// Portrait frame (40x40 placeholder).
		var portraitX = Std.int(Layout.LEFT_PANEL_W / 2) - 20;
		var portraitY = Layout.PLAY_Y + 8;
		screen.fillRect(portraitX, portraitY, 40, 40, 0xFF1A2848);
		screen.fillRect(portraitX,      portraitY,      40, 1, Chrome.BORDER);
		screen.fillRect(portraitX,      portraitY + 39, 40, 1, Chrome.BORDER);
		screen.fillRect(portraitX,      portraitY,      1,  40, Chrome.BORDER);
		screen.fillRect(portraitX + 39, portraitY,      1,  40, Chrome.BORDER);
		// Sparkle stays sprite-font for pixel-art continuity inside the portrait.
		Font.draw("*", screen, portraitX + 17, portraitY + 17, spriteOrange);

		var labelY = portraitY + 44;
		var nameStr = hero != null ? hero.name : "—";
		T.draw(nameStr, 4, labelY, T.BRIGHT);
		T.draw("Knight", 4, labelY + 10, T.ORANGE_BRIGHT);

		// Stat bars: HP / Mana / Attack / Defense.
		var barX = 4;
		var barW = Layout.LEFT_PANEL_W - 8;
		var barY = labelY + 26;
		if (hero != null) {
			T.draw('HP ${hero.level * 10}', barX, barY, T.BRIGHT);
			drawBar(screen, barX, barY + 10, barW, 3, 1.0, Chrome.BAR_HEALTH);

			T.draw('Mana ${hero.mana}', barX, barY + 16, T.BRIGHT);
			drawBar(screen, barX, barY + 26, barW, 3, hero.knowledge > 0 ? hero.mana / (hero.knowledge * 10.0) : 0, Chrome.BAR_MANA);

			T.draw('Army Atk ${hero.attack}', barX, barY + 32, T.BRIGHT);
			drawBar(screen, barX, barY + 42, barW, 3, hero.attack / 20.0, Chrome.BAR_ATTACK);

			T.draw('Army Def ${hero.defense}', barX, barY + 48, T.BRIGHT);
			drawBar(screen, barX, barY + 58, barW, 3, hero.defense / 20.0, Chrome.BAR_DEFEND);

			T.draw('MP ${hero.movementRemaining}', barX, barY + 70, T.DIM);
		}

		// Right panel (split into Day/Turn header, minimap area, actions).
		//Chrome.drawMenuPanel(screen, Layout.RIGHT_X, Layout.PLAY_Y, Layout.RIGHT_PANEL_W, Layout.PLAY_H);

		var phase = gameState.turnController.phase;
		var humanId = gameState.turnController.humanPlayerId;
		var humansTurn = switch (phase) { case PlayerTurn(id): id == humanId; case _: false; };

		// Turn label — sits directly below the day/month banner, just outside
		// the top-bar chrome, aligned to the banner's x and width. The
		// background is sprite-based (same banner 3-slice) so it lands in
		// the tileGroup layer and draws on top of the world tiles. A
		// fillRect would land in the primitives layer underneath them.
		var bannerX = 8 + 7 * 50;
		var btnW = 16 * 6; // matches the 96-wide day/month banner above
		var btnX = bannerX;
		var btnY = Layout.TOP_BAR_H + 4;
		var bannerL = spriteRegistry.get("DAY_MONTH_BANNER_LEFT");
		if (!bannerL.isNone()) {
			var bannerF = spriteRegistry.get("DAY_MONTH_BANNER_FILL");
			var bannerR = spriteRegistry.get("DAY_MONTH_BANNER_RIGHT");
			var TILE = 16;
			var tint = humansTurn
				? Color.get(-1, 245, 355, 555)  // brighter when it's the player's turn
				: Color.get(-1, 210, 320, 540); // default chrome tone
			screen.renderSpriteColored(btnX, btnY, bannerL, tint, 0);
			screen.renderSpriteColored(btnX + btnW - TILE, btnY, bannerR, tint, 0);
			var fx = btnX + TILE;
			while (fx < btnX + btnW - TILE) {
				screen.renderSpriteColored(fx, btnY, bannerF, tint, 0);
				fx += TILE;
			}
		}
		var turnLabel = switch (phase) {
			case PlayerTurn(id) if (id == humanId): "Your Turn";
			case PlayerTurn(_): "AI thinking";
			case NewDay: "New day...";
		};
		T.draw(turnLabel, btnX + 18, btnY + 2, T.BRIGHT);

		// Minimap label.
		T.draw("Map", Layout.RIGHT_X + Std.int(Layout.RIGHT_PANEL_W / 2) - 8, Layout.MINIMAP_Y - 10, T.BRIGHT);

		// Actions / log area (below minimap).
		var actY = Layout.ACTIONS_Y;
		T.draw("Log", Layout.RIGHT_X + 4, actY, T.BRIGHT);
		var msg = heroMover != null && heroMover.lastInteractionLog.length > 0 ? heroMover.lastInteractionLog : lastCombatLog;
		if (msg.length > 0) {
			// Wrap roughly at 22 chars/row.
			var i = 0, row = 0;
			while (i < msg.length && row < 4) {
				var slice = msg.substr(i, 22);
				T.draw(slice, Layout.RIGHT_X + 4, actY + 10 + row * 10, T.DIM);
				i += 22;
				row++;
			}
		}

		// Bottom strip: short debug breadcrumb.
		Chrome.drawMenuPanel(screen, 0, Layout.PLAY_Y + Layout.PLAY_H, Layout.SCREEN_W, Layout.BOT_BAR_H);
		T.draw('Map ${activeMapIndex + 1}/${world.maps.length}   [Tab] cycle  [F1] debug  [Enter] end turn',
			8, Layout.PLAY_Y + Layout.PLAY_H + 6, T.DIM);
	}

	static var resourceIconNames:Array<String> = [
		"RES_GOLD", "RES_WOOD", "RES_ORE", "RES_CRYSTAL",
		"RES_GEMS", "RES_SULFUR", "RES_MERCURY"
	];

	function renderResourceBar(screen:Screen, r:Resources, textCol:Int):Void {
		var values = [r.gold, r.wood, r.ore, r.crystal, r.gems, r.sulfur, r.mercury];
		// Visual layout per slot: icon (16) + 5 px gap + banner visible
		// (24) + 5 px gap = 50. The RESOURCE_BANNER_LEFT cap has 8 px of
		// transparent padding on its left edge, so we shift the LEFT-cap
		// tile back by 8 px (BANNER_LEFT_PAD) — its visible content then
		// begins exactly 5 px after the icon's right edge.
		var ICON_W = 16;
		var GAP = 5;
		var BANNER_LEFT_PAD = 8;
		var SLOT_PITCH = ICON_W + GAP + (32 - BANNER_LEFT_PAD) + GAP; // 50
		var iconY = (Layout.TOP_BAR_H - 16) >> 1;
		var bannerL = spriteRegistry.get("RESOURCE_BANNER_LEFT");
		var bannerR = spriteRegistry.get("RESOURCE_BANNER_RIGHT");
		for (i in 0...values.length) {
			var slotX = 8 + i * SLOT_PITCH;
			var iconId = spriteRegistry.get(resourceIconNames[i]);
			if (!iconId.isNone()) screen.renderSprite(slotX, iconY, iconId);
			// LEFT-cap tile is positioned so its visible content (cols 8..15)
			// lands at slotX + ICON_W + GAP = slotX + 21.
			var bannerTileX = slotX + ICON_W + GAP - BANNER_LEFT_PAD;
			if (!bannerL.isNone()) {
				screen.renderSprite(bannerTileX, iconY, bannerL);
				screen.renderSprite(bannerTileX + 16, iconY, bannerR);
			}
			// Value text sits inside the visible banner area, just past the
			// rounded LEFT cap. The banner's visible interior is rows 3..10
			// of the 16-tall tile (top/bottom borders + 2 px transparent
			// padding), so text drops by 3 px from the tile top — combined
			// with mago2's internal ascent padding this lands the digits
			// vertically centered on the readable yellow band.
			ChromeText.draw(abbrev(values[i]), slotX + ICON_W + GAP + 4, iconY - 1, textCol);
		}
	}

	/**
	 * Day/month banner sprite block. Anchored at (x, y); 5 tiles wide
	 * (80 px) so the inner content fits "Day NN  Mo N" comfortably.
	 */
	function renderDayMonthBanner(screen:Screen, x:Int, y:Int, day:Int, month:Int, textCol:Int):Void {
		var L = spriteRegistry.get("DAY_MONTH_BANNER_LEFT");
		if (L.isNone()) return;
		var F = spriteRegistry.get("DAY_MONTH_BANNER_FILL");
		var R = spriteRegistry.get("DAY_MONTH_BANNER_RIGHT");
		var TILE = 16;
		var W = TILE * 6; // 96 px — fits to the right of the 7-slot resource bar
		var col = engine.gfx.Color.get(-1, 210, 320, 540);
		screen.renderSpriteColored(x, y, L, col, 0);
		screen.renderSpriteColored(x + W - TILE, y, R, col, 0);
		var fx = x + TILE;
		while (fx < x + W - TILE) {
			screen.renderSpriteColored(fx, y, F, col, 0);
			fx += TILE;
		}
		ChromeText.draw('Day ${day}  Month ${month}', x + TILE + 2, y + 2, textCol);
	}

	/**
	 * Compact value formatter for HUD slots — keeps the rendered text to at
	 * most 4 characters so the resource bar stays packed regardless of how
	 * rich the player gets.
	 *
	 *   0..9999       => "9999"
	 *   10K..999K     => "10K"
	 *   1M..999M      => "1M"
	 *   1B..999B      => "1B"
	 *   ≥ 1000B       => "999B" (clamped, sentinel — game won't see it)
	 */
	public static function abbrev(n:Int):String {
		if (n < 0) return '-' + abbrev(-n);
		if (n < 10000)        return '$n';
		if (n < 1000000)      return Std.int(n / 1000)       + 'K';
		if (n < 1000000000)   return Std.int(n / 1000000)    + 'M';
		var b = Std.int(n / 1000000000);
		if (b > 999) b = 999;
		return b + 'B';
	}

	// ------------------------------------------------------------------------
	// Map objects, fog, path preview
	// ------------------------------------------------------------------------

	function renderMapObjects(screen:Screen, camX:Int, camY:Int, activeMapIndex:Int, fogEnabled:Bool):Void {
		var m = gameState.world.maps[activeMapIndex];
		var fog = gameState.players[0].fogByMap[activeMapIndex];
		for (i in 1...m.objects.length) {
			var o = m.objects[i];
			if (o == null) continue;
			if (o == hero) continue;
			if (fogEnabled && fog != null && fog.get(o.x, o.y) == Fog.UNSEEN) continue;
			MapObjectRenderer.render(o, screen, camOffsetX(camX), camOffsetY(camY));
		}
	}

	function renderFog(screen:Screen, camX:Int, camY:Int, activeMapIndex:Int, fogEnabled:Bool):Void {
		if (!fogEnabled) return;
		var fog = gameState.players[0].fogByMap[activeMapIndex];
		if (fog == null) return;
		var m = gameState.world.maps[activeMapIndex];
		var fogPalette = new TerrainPalette(Color.get(0, 0, 0, 0));
		var x0 = Std.int(camX / TerrainSprites.tileW);
		var y0 = Std.int(camY / TerrainSprites.tileH);
		var x1 = Std.int((camX + Layout.PLAY_W) / TerrainSprites.tileW) + 1;
		var y1 = Std.int((camY + Layout.PLAY_H) / TerrainSprites.tileH) + 1;
		screen.setOffset(camOffsetX(camX), camOffsetY(camY));
		for (ty in y0...y1) {
			if (ty < 0 || ty >= m.h) continue;
			for (tx in x0...x1) {
				if (tx < 0 || tx >= m.w) continue;
				if (fog.get(tx, ty) != Fog.UNSEEN) continue;
				TerrainSprites.renderMeta(screen, tx, ty, "BASE_FULL", fogPalette);
			}
		}
		screen.setOffset(0, 0);
	}

	function renderPathPreview(screen:Screen, camX:Int, camY:Int, activeMapIndex:Int):Void {
		if (hero == null || hero.pendingPath == null) return;
		var reachableCol = Color.get(-1, 252, 252, 252); // bright green
		var blockedCol   = Color.get(-1, 511, 511, 511); // red-orange
		var prevMap = hero.mapIdx;
		var prevX = hero.x;
		var prevY = hero.y;
		for (i in 0...hero.pendingPath.length) {
			var step = hero.pendingPath[i];
			var col = step.cumulativeCost <= hero.movementRemaining ? reachableCol : blockedCol;
			if (step.map == activeMapIndex && prevMap == activeMapIndex) {
					MovementArrowRenderer.renderInCell(screen,
						step.x * TerrainSprites.tileW - camOffsetX(camX),
						step.y * TerrainSprites.tileH - camOffsetY(camY),
						TerrainSprites.tileW, TerrainSprites.tileH,
						step.x - prevX, step.y - prevY,
						col, i < hero.pendingPath.length - 1);
			}
			prevMap = step.map;
			prevX = step.x;
			prevY = step.y;
		}
	}

	// ------------------------------------------------------------------------
	// Minimap
	// ------------------------------------------------------------------------

	static inline var MM_PIXEL = 1;
	static inline var MM_PAD = 3;

	function renderMinimap(camX:Int, camY:Int, activeMapIndex:Int, fogEnabled:Bool):Void {
		var m = gameState.world.maps[activeMapIndex];
		var fog = gameState.players[0].fogByMap[activeMapIndex];
		var mw = m.w * MM_PIXEL;
		var mh = m.h * MM_PIXEL;
		// Anchor inside the right chrome panel (replaces top-right floater).
		var ox = Layout.RIGHT_X + Std.int((Layout.RIGHT_PANEL_W - mw) / 2);
		var oy = Layout.MINIMAP_Y + Std.int((Layout.MINIMAP_H - mh) / 2);

		// Frame.
		gpuRenderer.fillRect(ox - 1, oy - 1, mw + 2, mh + 2, 0xFFCCCCCC);
		gpuRenderer.fillRect(ox,     oy,     mw,     mh,     0xFF000000);

		for (y in 0...m.h) {
			for (x in 0...m.w) {
				if (fogEnabled && fog != null && fog.get(x, y) == Fog.UNSEEN) continue;
				var t = m.mapTile(x, y);
				gpuRenderer.fillRect(ox + x * MM_PIXEL, oy + y * MM_PIXEL, MM_PIXEL, MM_PIXEL,
					terrainColor(t.terrain, t.passable));
			}
		}

		// Static map objects (mines, towns, piles, wandering stacks, AI heroes).
		for (i in 1...m.objects.length) {
			var o = m.objects[i];
			if (o == null) continue;
			if (o == hero) continue;
			if (fogEnabled && fog != null && fog.get(o.x, o.y) == Fog.UNSEEN) continue;
			gpuRenderer.fillRect(ox + o.x * MM_PIXEL, oy + o.y * MM_PIXEL, MM_PIXEL, MM_PIXEL, objectColor(o));
		}

		// Player hero (always bright).
		if (hero != null && hero.mapIdx == activeMapIndex) {
			gpuRenderer.fillRect(ox + hero.x * MM_PIXEL, oy + hero.y * MM_PIXEL, MM_PIXEL, MM_PIXEL, 0xFFFFFFFF);
		}

		// Camera viewport rectangle.
		var vx0 = Std.int(camX / TerrainSprites.tileW);
		var vy0 = Std.int(camY / TerrainSprites.tileH);
		var vx1 = Std.int((camX + Layout.PLAY_W - 1) / TerrainSprites.tileW);
		var vy1 = Std.int((camY + Layout.PLAY_H - 1) / TerrainSprites.tileH);
		if (vx0 < 0) vx0 = 0;
		if (vy0 < 0) vy0 = 0;
		if (vx1 >= m.w) vx1 = m.w - 1;
		if (vy1 >= m.h) vy1 = m.h - 1;
		var rectCol = 0xFFFFB000;
		var rx = ox + vx0 * MM_PIXEL;
		var ry = oy + vy0 * MM_PIXEL;
		var rw = (vx1 - vx0 + 1) * MM_PIXEL;
		var rh = (vy1 - vy0 + 1) * MM_PIXEL;
		gpuRenderer.fillRect(rx,          ry,          rw, 1, rectCol);
		gpuRenderer.fillRect(rx,          ry + rh - 1, rw, 1, rectCol);
		gpuRenderer.fillRect(rx,          ry,          1,  rh, rectCol);
		gpuRenderer.fillRect(rx + rw - 1, ry,          1,  rh, rectCol);
	}

	static function terrainColor(t:TerrainType, passable:Bool):Int {
		return switch (t) {
			case Grass: 0xFF345834;
			case Dirt:  0xFF6b4a2e;
			case Sand:  0xFFcab885;
			case Snow:  0xFFdce4ec;
			case Swamp: 0xFF3a4628;
			case Rough: 0xFF7c6852;
			case Lava:  0xFFc04020;
			case Water: 0xFF2c4880;
			case Road:  0xFF8a734a;
			case Rock:  0xFF202020;
			case Wall:  0xFF181818;
			default:    0xFF444444;
		}
	}

	static function objectColor(o:MapObject):Int {
		if (Std.isOfType(o, Town))           return 0xFFFFFFFF;
		if (Std.isOfType(o, Mine))           return 0xFFFFD700;
		if (Std.isOfType(o, ResourcePile))   return 0xFFFFFF80;
		if (Std.isOfType(o, WanderingStack)) return 0xFFFF4040;
		if (Std.isOfType(o, Hero))           return 0xFF40C0FF; // enemy hero
		return 0xFFCCCCCC;
	}

	// ------------------------------------------------------------------------
	// Hover tooltip
	// ------------------------------------------------------------------------

	function renderHoverTooltip(screen:Screen, input:InputHandler, camX:Int, camY:Int, activeMapIndex:Int, fogEnabled:Bool):Void {
		// Only show tooltips when the cursor is inside the play area.
		if (input.mouseX < Layout.PLAY_X || input.mouseX >= Layout.PLAY_X + Layout.PLAY_W) return;
		if (input.mouseY < Layout.PLAY_Y || input.mouseY >= Layout.PLAY_Y + Layout.PLAY_H) return;
		var t = input.screenToTile(camX, camY, TerrainSprites.tileW);
		var m = gameState.world.maps[activeMapIndex];
		if (!m.inBounds(t.tx, t.ty)) return;
		var fog = gameState.players[0].fogByMap[activeMapIndex];
		if (fogEnabled && fog != null && fog.get(t.tx, t.ty) == Fog.UNSEEN) return;
		var tile = m.mapTile(t.tx, t.ty);
		if (tile.objectId <= 0) return;
		var o = m.objects[tile.objectId];
		if (o == null) return;
		var label = describeObject(o);
		if (label == null) return;
		var col = Color.get(0, 555, 555, 555);
		var x = input.mouseX + 6;
		var y = input.mouseY - 8;
		if (y < 0) y = input.mouseY + 8;
		var rightEdge = Layout.PLAY_X + Layout.PLAY_W;
		if (x + label.length * 8 > rightEdge) x = rightEdge - label.length * 8;
		Font.draw(label, screen, x, y, col);
	}

	static function describeObject(o:MapObject):String {
		if (Std.isOfType(o, ResourcePile)) {
			var p:ResourcePile = cast o;
			return '${p.amount} ${p.kind.shortName()}';
		}
		if (Std.isOfType(o, Mine)) {
			var m:Mine = cast o;
			var ownerStr = m.owner < 0 ? "neutral" : (m.owner == 0 ? "yours" : "rival");
			return '${m.kind.shortName()} mine (+${m.dailyYield}/day, $ownerStr)';
		}
		if (Std.isOfType(o, Town)) {
			var t:Town = cast o;
			var ownerStr = t.owner < 0 ? "neutral" : (t.owner == 0 ? "yours" : "rival");
			return '${t.name} ($ownerStr)';
		}
		if (Std.isOfType(o, WanderingStack)) {
			var s:WanderingStack = cast o;
			if (s.army.stacks.length == 0) return "empty stack";
			var first = s.army.stacks[0];
			return '${first.count} ${first.creature.name}';
		}
		if (Std.isOfType(o, Hero)) {
			var h:Hero = cast o;
			return '${h.name} lvl ${h.level}';
		}
		return null;
	}

	// ------------------------------------------------------------------------
	// End screen
	// ------------------------------------------------------------------------

	static function renderEndScreen(screen:Screen, gameWinner:game.core.Player):Void {
		var col = Color.get(0, 552, 552, 552);
		var msg = (gameWinner.id == 0) ? "VICTORY!" : "DEFEAT...";
		var x = Std.int((screen.w - msg.length * 8) / 2);
		var y = Std.int(screen.h / 2 - 4);
		Font.draw(msg, screen, x, y, col);
		Font.draw('${gameWinner.name} controls the realm', screen, Std.int((screen.w - 31 * 8) / 2), y + 12, col);
	}

	// ------------------------------------------------------------------------
	// Debug overlay
	// ------------------------------------------------------------------------

	function renderDebugOverlay(screen:Screen, input:InputHandler, camX:Int, camY:Int, activeMapIndex:Int, lastClickedTile:{ tx:Int, ty:Int, map:Int }):Void {
		var m = gameState.world.maps[activeMapIndex];
		var t = input.screenToTile(camX, camY, TerrainSprites.tileW);
		var col = Color.get(0, 555, 555, 555);
		var dim = Color.get(0, 333, 333, 333);

		var lines = [
			'mouse  ${input.mouseX}, ${input.mouseY}',
			'tile   ${t.tx}, ${t.ty}',
			'mods   ${input.shift ? "S" : "."} ${input.ctrl ? "C" : "."} ${input.alt ? "A" : "."}',
			lastClickedTile == null
				? 'last   none'
				: 'last   ${lastClickedTile.tx}, ${lastClickedTile.ty} (m${lastClickedTile.map + 1})'
		];

		var hoverLine = 'hover  -';
		if (m.inBounds(t.tx, t.ty)) {
			var mt = m.mapTile(t.tx, t.ty);
			hoverLine = 'hover  ${terrainName(mt.terrain)} cost ${mt.movementCost}${mt.passable ? "" : " IMPASSABLE"}';
		}
		lines.push(hoverLine);

		var y = 12;
		for (line in lines) {
			Font.draw(line, screen, 2, y, col);
			y += 8;
		}
	}

	static function terrainName(t:TerrainType):String {
		return switch (t) {
			case Grass: "Grass";
			case Dirt:  "Dirt";
			case Sand:  "Sand";
			case Snow:  "Snow";
			case Swamp: "Swamp";
			case Rough: "Rough";
			case Lava:  "Lava";
			case Water: "Water";
			case Road:  "Road";
			case Rock:  "Rock";
			case Wall:  "Wall";
			default:    "?";
		}
	}
}
