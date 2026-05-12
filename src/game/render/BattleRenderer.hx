package game.render;

import engine.gfx.ChromeText;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.gfx.SpriteRegistry;
import game.Chrome;
import game.combat.TerrainProfile;
import game.level.tile.TerrainKind;
import game.level.tile.TerrainSprites;
import game.Layout;
import game.combat.BattleScene.ActionMenuItem;
import game.combat.BattleGrid;
import game.combat.BattleScene;
import game.combat.BattleUnit;
import game.combat.BattleVisibility;
import game.combat.Side;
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
	// 9-slice menu frame sprites live in Font.menu*; here we only keep
	// the row-selector trio used by the dropdown menu.
	static var selectorL:SpriteId = SpriteId.NONE;
	static var selectorR:SpriteId = SpriteId.NONE;
	static var selectorFill:SpriteId = SpriteId.NONE;

	// Palette passed to the COMBAT_TREE / COMBAT_TREE_ALT metatiles. The art
	// uses palette slot 0; the others are unused so we leave them at -1
	// (passthrough) and pick a green tint that reads against the woods base.
	// Bush overlay color tint reserved for future use (currently unused since
	// Tiny Swords bush sprites carry their own color).

	public static inline var MENU_TILE = 16;
	public static inline var MENU_PAD_X = 8;
	public static inline var MENU_PAD_Y = 4;
	public static inline var END_TURN_BTN_W = 80; // 5 selector tiles
	public static inline var END_TURN_BTN_H = 16;
	public static inline var END_TURN_BTN_PAD = 8;

	// Camera-aware cell-to-pixel helpers. The grid is virtually as large as
	// W*CELL × H*CELL; the camera scrolls a viewport across it.
	static inline function cellPx(scene:BattleScene, x:Int):Int
		return Std.int(BattleScene.ORIGIN_X + x * BattleGrid.CELL - scene.camPxX);
	static inline function cellPy(scene:BattleScene, y:Int):Int
		return Std.int(BattleScene.ORIGIN_Y + y * BattleGrid.CELL - scene.camPxY);

	public static function render(scene:BattleScene, screen:Screen, mouseX:Int = -1, mouseY:Int = -1):Void {
		bindSprites(screen);
		var blueCol   = Color.get(0, 224, 234, 244);
		var orangeCol = Color.get(0, 542, 543, 532);
		var redCol    = Color.get(0, 522, 521, 511);
		var bothCol   = Color.get(0, 424, 324, 524);
		var hoverCol  = Color.get(0, 555, 555, 555);
		var previewCol = Color.get(0, 553, 553, 542);

		var grid = scene.grid;
		var vis = scene.visibilityFor(scene.viewingSide());
		var previewDestX = -1, previewDestY = -1;
		switch (scene.phase) {
			case MovePreview(_, dx, dy, _): previewDestX = dx; previewDestY = dy;
			default:
		}

		// Cull to the visible window so off-screen cells don't bleed into
		// chrome panels. One-cell pad on each side to cover edge fractions.
		var firstX = Std.int(scene.camPxX / BattleGrid.CELL) - 1;
		var lastX  = firstX + Std.int(BattleScene.VIEW_W / BattleGrid.CELL) + 3;
		var firstY = Std.int(scene.camPxY / BattleGrid.CELL) - 1;
		var lastY  = firstY + Std.int(BattleScene.VIEW_H / BattleGrid.CELL) + 3;
		if (firstX < 0) firstX = 0;
		if (firstY < 0) firstY = 0;
		if (lastX > BattleGrid.W) lastX = BattleGrid.W;
		if (lastY > BattleGrid.H) lastY = BattleGrid.H;

		for (y in firstY...lastY) {
			for (x in firstX...lastX) {
				var idx = grid.cellIndex(x, y);
				var terrain = grid.terrain[idx];
				var kind = profileToKind(terrain);
				var px = cellPx(scene, x);
				var py = cellPy(scene, y);

				// Grass tiles use a 9-slice based on which sides have a lower
				// neighbor (cliff edges); other surfaces draw a single tile.
				var mask = lowerNeighborMask(grid, x, y);

				// Edge/corner grass cells have transparent pixels in their
				// cliff-face regions. Render water underneath any grass cell
				// that has a lower neighbor so those transparent gaps show
				// water instead of black void.
				if ((kind == Grass || kind == Bush) && mask != 0) {
					TerrainSprites.renderCellAt(screen, px, py, WaterDeep, 0);
				}

				if (kind == Bush) {
					// Bush overlay sits on grass; render the grass underneath.
					TerrainSprites.renderCellAt(screen, px, py, Grass, mask);
				} else if (kind == Bridge) {
					// Bridges typically span water — render water beneath.
					TerrainSprites.renderCellAt(screen, px, py, WaterDeep, 0);
				}
				TerrainSprites.renderCellAt(screen, px, py, kind, mask);

				// Cliff wall overlay. This cell sits at the foot of a cliff
				// when any cardinal neighbor has higher elevation. Tiny Swords
				// cliff sprites are designed to drop "into" the lower cell
				// from the higher cell visually, so we render them here on the
				// lower cell, on top of its base surface.
				renderCliffOverlay(scene, screen, x, y, px, py, kind);

				// Translucent overlay layer for movement/attack range, hover,
				// preview, fog. Opaque sprites underneath stay legible.
				var overlayCol:Int = 0;
				if (scene.activeOverlay != null && scene.selectedUnit != null) {
					var ov = scene.activeOverlay;
					if      (ov.attackableFromHere[idx])                       overlayCol = redCol;
					else if (ov.attackableFromMove[idx])                       overlayCol = orangeCol;
					else if (ov.reachable[idx] && ov.attackRangeFromHere[idx]) overlayCol = bothCol;
					else if (ov.attackRangeFromHere[idx])                      overlayCol = redCol;
					else if (ov.reachable[idx])                                overlayCol = blueCol;
					else if (ov.attackRangeAfterMove[idx])                     overlayCol = orangeCol;
				}
				if (x == previewDestX && y == previewDestY) overlayCol = previewCol;
				if (x == scene.hoverCell.x && y == scene.hoverCell.y) overlayCol = hoverCol;
				if (scene.fogOfWar && !vis.tileVisible[idx]) overlayCol = Color.get(0, 112, 112, 123);
				if (overlayCol != 0) {
					// Replace top-byte alpha with ~67% for translucent overlay.
					var rgba = (overlayCol & 0x00FFFFFF) | 0xAA000000;
					screen.fillRect(px, py, BattleGrid.CELL, BattleGrid.CELL, rgba);
				}
			}
		}
		renderMovementGrid(scene, screen);
		renderMovementArrows(scene, screen);
		renderAIMovementArrows(scene, screen);

		// Units always render — battle FoW is cosmetic-only, tiles get a
		// gray tint outside friendly vision but units are never hidden.
		for (u in scene.units) {
			if (!u.isAlive()) continue;
			if (isSlidingUnit(scene, u)) continue;
			renderUnit(scene, screen, u, cellPx(scene, u.x), cellPy(scene, u.y));
		}
		renderSlidingUnit(scene, screen);

		// Selected-unit highlight.
		if (scene.selectedUnit != null) {
			var hi = Color.get(-1, 555, 550, 530);
			screen.renderSpriteColored(
				cellPx(scene, scene.selectedUnit.x),
				cellPy(scene, scene.selectedUnit.y),
				cursorSelected, hi, 0);
		}

		// Chrome panels render on top of battle content so any bleed past
		// the play-area edges is covered. Action menu and End Turn button
		// follow chrome so they sit above the panels they live on.
		renderChrome(scene, screen);
		renderEndTurnButton(scene, screen, mouseX, mouseY);
		switch (scene.phase) {
			case MovePreview(unit, dx, dy, _):
				renderActionMenu(scene, screen, dx, dy, mouseX, mouseY);
			default:
		}
	}

	public static function endTurnButtonRect():{x:Int, y:Int, w:Int, h:Int} {
		var by = Layout.PLAY_Y + Layout.PLAY_H + Std.int((Layout.BOT_BAR_H - END_TURN_BTN_H) / 2);
		return {
			x: Layout.SCREEN_W - END_TURN_BTN_W - END_TURN_BTN_PAD,
			y: by,
			w: END_TURN_BTN_W,
			h: END_TURN_BTN_H
		};
	}

	public static function hitTestEndTurnButton(scene:BattleScene, mouseX:Int, mouseY:Int):Bool {
		var r = endTurnButtonRect();
		return mouseX >= r.x && mouseX < r.x + r.w
			&& mouseY >= r.y && mouseY < r.y + r.h;
	}

	static function renderEndTurnButton(scene:BattleScene, screen:Screen, mouseX:Int, mouseY:Int):Void {
		var r = endTurnButtonRect();
		var hovered = hitTestEndTurnButton(scene, mouseX, mouseY);
		var col = Color.get(-1, 210, 320, 540);
		// 3-slice selector as the button skin.
		screen.renderSpriteColored(r.x, r.y, selectorL, col, 0);
		var rightX = r.x + r.w - MENU_TILE;
		screen.renderSpriteColored(rightX, r.y, selectorR, col, 0);
		var fx = r.x + MENU_TILE;
		while (fx < rightX) {
			screen.renderSpriteColored(fx, r.y, selectorFill, col, 0);
			fx += MENU_TILE;
		}
		var label = scene.isResolved() ? "Dismiss" : "End Turn";
		var labelW = ChromeText.measure(label);
		var textX = r.x + Std.int((r.w - labelW) / 2);
		var textColor = hovered ? ChromeText.ORANGE_BRIGHT : ChromeText.BRIGHT;
		ChromeText.draw(label, textX, r.y + 2, textColor);
	}

	static function renderChrome(scene:BattleScene, screen:Screen):Void {
		var col    = Color.get(0, 555, 555, 555);
		var dim    = Color.get(0, 333, 333, 333);
		var orange = Color.get(0, 540, 320, 100);

		var T = ChromeText;

		// Top resource-style strip — battle-mode header.
		Chrome.drawMenuPanel(screen, 0, 0, Layout.SCREEN_W, Layout.TOP_BAR_H);
		var weatherLabel = switch (scene.grid.weather) {
			case Rain: "  RAIN";
			case Snow: "  SNOW";
			default: "";
		};
		T.draw('Round ${scene.roundNumber}$weatherLabel   ${scene.lastResolutionLog}',
			8, 6, T.BRIGHT);

		// Left panel — attacker hero stats and selected-unit info.
		Chrome.drawMenuPanel(screen, 0, Layout.PLAY_Y, Layout.LEFT_PANEL_W, Layout.PLAY_H);
		renderSidePanel(scene, screen, Attacker, 0, Layout.PLAY_Y, Layout.LEFT_PANEL_W, "Attacker");

		// Right panel — defender hero stats and the active selection summary.
		Chrome.drawMenuPanel(screen, Layout.RIGHT_X, Layout.PLAY_Y, Layout.RIGHT_PANEL_W, Layout.PLAY_H);
		renderSidePanel(scene, screen, Defender, Layout.RIGHT_X, Layout.PLAY_Y, Layout.RIGHT_PANEL_W, "Defender");

		// Bottom strip — hosts the End Turn button (drawn after chrome by render()).
		Chrome.drawMenuPanel(screen, 0, Layout.PLAY_Y + Layout.PLAY_H, Layout.SCREEN_W, Layout.BOT_BAR_H);
	}

	static function renderSidePanel(scene:BattleScene, screen:Screen, side:Side,
	                                 px:Int, py:Int, pw:Int, heading:String):Void {
		var T = ChromeText;
		T.draw(heading, px + 4, py + 4, T.ORANGE_BRIGHT);

		// On the active side's panel, show the selected-unit summary if any.
		if (side == scene.currentSide && scene.selectedUnit != null) {
			var u = scene.selectedUnit;
			T.draw('Selected:', px + 4, py + 84, T.ORANGE_BRIGHT);
			T.draw(u.tacticalName(), px + 4, py + 96, T.BRIGHT);
			T.draw('HP ${u.visualHp()}/10', px + 4, py + 108, T.DIM);
			if (u.ammo > 0) T.draw('Ammo ${u.ammo}', px + 4, py + 120, T.DIM);
			if (u.defending) T.draw('Defending', px + 4, py + 132, T.ORANGE_BRIGHT);
		}
	}

	static function bindSprites(screen:Screen):Void {
		var registry = screen.spriteRegistry;
		if (registry == null || registry == boundRegistry) return;
		boundRegistry = registry;
		cursorSelected = registry.get("CURSOR_SELECTED");
		movementGrid = registry.get("MOVEMENT_GRID");
		selectorL = registry.get("FRAME_MENU_SELECTOR_LEFT");
		selectorR = registry.get("FRAME_MENU_SELECTOR_RIGHT");
		selectorFill = registry.get("FRAME_MENU_SELECTOR_FILL");
	}

	static function renderMovementGrid(scene:BattleScene, screen:Screen):Void {
		if (scene.selectedUnit == null || scene.activeOverlay == null) return;
		var ov = scene.activeOverlay;
		var moveCol   = Color.get(-1, 330, 440, 550);
		var attackCol = Color.get(-1, 550, 330, 330);
		var bothCol   = Color.get(-1, 550, 330, 550);
		var n = scene.grid.occupants.length;
		for (idx in 0...n) {
			var reach = ov.reachable[idx];
			var shoot = ov.attackRangeFromHere[idx];
			var c:Int;
			if      (reach && shoot) c = bothCol;
			else if (reach)          c = moveCol;
			else if (shoot)          c = attackCol;
			else continue;
			var x = idx % BattleGrid.W;
			var y = Std.int(idx / BattleGrid.W);
			screen.renderSpriteColored(cellPx(scene, x), cellPy(scene, y), movementGrid, c, 0);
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
				cellPx(scene, x), cellPy(scene, y),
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
				cellPx(scene, step.x), cellPy(scene, step.y),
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
		var px = Std.int(BattleScene.ORIGIN_X + pos.x * BattleGrid.CELL - scene.camPxX);
		var py = Std.int(BattleScene.ORIGIN_Y + pos.y * BattleGrid.CELL - scene.camPxY);
		renderUnit(scene, screen, unit, px, py);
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

	/**
	 * Action-menu sizing. The frame is a 16×16 9-slice; each menu row is one
	 * 16-tall slot inside the inner area. Width is sized to the longest
	 * label rounded up to a 16-pixel multiple, with a minimum that fits the
	 * 3-piece selector (left cap + fill + right cap = 48).
	 */
	public static function actionMenuSize(scene:BattleScene):{w:Int, h:Int} {
		var maxLabelW = 0;
		for (item in scene.actionMenu) {
			var w = ChromeText.measure(labelFor(item));
			if (w > maxLabelW) maxLabelW = w;
		}
		var innerW = maxLabelW + MENU_PAD_X * 2;
		// Round up to next 16-multiple.
		innerW = ((innerW + MENU_TILE - 1) >> 4) << 4;
		if (innerW < 48) innerW = 48;
		return {w: innerW + MENU_TILE * 2, h: scene.actionMenu.length * MENU_TILE + MENU_TILE * 2};
	}

	public static function actionMenuOrigin(scene:BattleScene):{x:Int, y:Int} {
		switch (scene.phase) {
			case MovePreview(_, dx, dy, _):
				var size = actionMenuSize(scene);
				var ax = cellPx(scene, dx + 1) + 2;
				var ay = cellPy(scene, dy);
				// Flip to left side if a right-anchor would overflow the play area.
				if (ax + size.w > Layout.PLAY_X + Layout.PLAY_W) {
					ax = cellPx(scene, dx) - size.w - 2;
				}
				if (ax < Layout.PLAY_X) ax = Layout.PLAY_X;
				if (ay + size.h > Layout.PLAY_Y + Layout.PLAY_H) {
					ay = Layout.PLAY_Y + Layout.PLAY_H - size.h;
				}
				if (ay < Layout.PLAY_Y) ay = Layout.PLAY_Y;
				return {x: ax, y: ay};
			default:
				return {x: 0, y: 0};
		}
	}

	static function renderActionMenu(scene:BattleScene, screen:Screen, dx:Int, dy:Int, mouseX:Int, mouseY:Int):Void {
		var origin = actionMenuOrigin(scene);
		var size = actionMenuSize(scene);
		Chrome.drawMenuPanel(screen, origin.x, origin.y, size.w, size.h);
		var innerX = origin.x + MENU_TILE;
		var innerW = size.w - MENU_TILE * 2;
		var hoverIdx = hitTestActionMenu(scene, mouseX, mouseY);
		for (i in 0...scene.actionMenu.length) {
			var rowY = origin.y + MENU_TILE + i * MENU_TILE;
			drawMenuRow(screen, innerX, rowY, innerW, i == hoverIdx);
			var label = labelFor(scene.actionMenu[i]);
			var color = (i == hoverIdx) ? ChromeText.ORANGE_BRIGHT : ChromeText.BRIGHT;
			// mago2/12px in a 16-tall row — nudge down a hair to vertically center.
			ChromeText.draw(label, innerX + MENU_PAD_X, rowY + 2, color);
		}
	}

	static function drawMenuRow(screen:Screen, innerX:Int, rowY:Int, innerW:Int, hovered:Bool):Void {
		var col = Color.get(-1, 210, 320, 540);
		if (hovered) {
			screen.renderSpriteColored(innerX, rowY, selectorL, col, 0);
			var rightX = innerX + innerW - MENU_TILE;
			screen.renderSpriteColored(rightX, rowY, selectorR, col, 0);
			var fx = innerX + MENU_TILE;
			while (fx < rightX) {
				screen.renderSpriteColored(fx, rowY, selectorFill, col, 0);
				fx += MENU_TILE;
			}
		} else {
			var fx = innerX;
			var rightX = innerX + innerW;
			while (fx < rightX) {
				screen.renderSpriteColored(fx, rowY, Font.menuFill, col, 0);
				fx += MENU_TILE;
			}
		}
	}

	public static function hitTestActionMenu(scene:BattleScene, mouseX:Int, mouseY:Int):Int {
		switch (scene.phase) {
			case MovePreview(_, _, _, _):
				var origin = actionMenuOrigin(scene);
				var size = actionMenuSize(scene);
				if (mouseX < origin.x + MENU_TILE || mouseX >= origin.x + size.w - MENU_TILE) return -1;
				var rel = mouseY - (origin.y + MENU_TILE);
				if (rel < 0) return -1;
				var idx = Std.int(rel / MENU_TILE);
				if (idx < 0 || idx >= scene.actionMenu.length) return -1;
				return idx;
			default:
				return -1;
		}
	}

	static function labelFor(item:ActionMenuItem):String {
		return switch (item) {
			case AttackTarget(t): 'Attack ${t.tacticalName()}';
			case MoveOnly:        "Move";
			case DefendInPlace:   "Defend";
			case WaitInPlace:     "Wait";
			case CancelPreview:   "Cancel";
		};
	}

	/** Map the mechanical TerrainProfile to the rendered TerrainKind. */
	static function profileToKind(p:TerrainProfile):TerrainKind {
		return switch (p.name) {
			case "Water", "River": WaterDeep;
			case "Bridge":         Bridge;
			case "Woods":          Bush;
			case "Rough":          Cliff;
			default:               Grass;  // Plain, Road, Shoal, etc.
		};
	}

	/**
	 * 4-bit cardinal mask: bit set when the neighbor in that direction has
	 * LOWER elevation than the cell at (x,y). Off-map neighbors count as
	 * lower so the map edges show cliff faces (the playable area reads as a
	 * plateau surrounded by void/water, matching the Tiny Swords promo look).
	 */
	static function lowerNeighborMask(grid:BattleGrid, x:Int, y:Int):Int {
		var elev = grid.elevation[grid.cellIndex(x, y)];
		var mask = 0;
		if (lowerAt(grid, x,     y - 1, elev)) mask |= 1;  // N
		if (lowerAt(grid, x + 1, y,     elev)) mask |= 2;  // E
		if (lowerAt(grid, x,     y + 1, elev)) mask |= 4;  // S
		if (lowerAt(grid, x - 1, y,     elev)) mask |= 8;  // W
		return mask;
	}

	static inline function lowerAt(grid:BattleGrid, cx:Int, cy:Int, refElev:Int):Bool {
		if (cx < 0 || cy < 0 || cx >= BattleGrid.W || cy >= BattleGrid.H) return true;
		return grid.elevation[grid.cellIndex(cx, cy)] < refElev;
	}

	static inline function higherAt(grid:BattleGrid, cx:Int, cy:Int, refElev:Int):Bool {
		if (cx < 0 || cy < 0 || cx >= BattleGrid.W || cy >= BattleGrid.H) return false;
		return grid.elevation[grid.cellIndex(cx, cy)] > refElev;
	}

	/**
	 * Draw a stone-wall sprite on top of this cell's surface when an adjacent
	 * cardinal neighbor has higher elevation. Tiny Swords convention: cliff
	 * walls face south (the camera) — north-facing walls render TS_CLIFF_BM /
	 * BL / BR (with WATER_ variants when this cell is water). For east- and
	 * west-facing drops (vertical walls in screen space) we fall back to the
	 * `TS_CLIFF_L` / `_R` side variants.
	 */
	static function renderCliffOverlay(
		scene:BattleScene, screen:Screen,
		x:Int, y:Int, px:Int, py:Int, kind:TerrainKind
	):Void {
		var grid = scene.grid;
		var elev = grid.elevation[grid.cellIndex(x, y)];
		var nHigher = higherAt(grid, x,     y - 1, elev);
		var eHigher = higherAt(grid, x + 1, y,     elev);
		var wHigher = higherAt(grid, x - 1, y,     elev);
		if (!nHigher && !eHigher && !wHigher) return;

		var isWater = (kind == WaterDeep);

		if (nHigher) {
			// North-facing wall sits along the top edge of this cell.
			// Corner variants when an adjacent E/W neighbor is also higher
			// (i.e. the wall turns the corner here).
			var sprite:SpriteId;
			if (wHigher) {
				sprite = isWater ? TerrainSprites.cliffWaterBL : TerrainSprites.cliffBL;
			} else if (eHigher) {
				sprite = isWater ? TerrainSprites.cliffWaterBR : TerrainSprites.cliffBR;
			} else {
				sprite = isWater ? TerrainSprites.cliffWaterBM : TerrainSprites.cliffBM;
			}
			screen.renderSprite(px, py, sprite);
		} else if (eHigher) {
			// East-facing wall (higher neighbor to the east): use the cliff-L
			// variant (grass-on-left + cliff face on right works as a "wall
			// facing east into this cell").
			screen.renderSprite(px, py, TerrainSprites.cliffL);
		} else if (wHigher) {
			screen.renderSprite(px, py, TerrainSprites.cliffR);
		}
	}
}
