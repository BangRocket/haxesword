# SpriteId v2 Migration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Migrate the live game's renderers from the legacy `screen.render(tile:Int, colors:Int, bits:Int)` magic-number API to the atlas-driven `screen.renderSprite(id:SpriteId, flip:Int)` API, slice by slice. Each slice ships in its own commit with a visual diff against the legacy build.

**Architecture:** Authored manifests under `res/atlases/*.json` carve real sprite sheets (sprites_ui.png, sprites_terrain.png, sprites_items.png, sprites_player.png, sprites_monsters.png) into 32×32 grids of 8×8 sprites and bind palette colors via `Color.get(...)` 4-subcolor packing. SpriteIds are cached in fields on the consumer (`Game`, `Player`, tile classes, etc.) so per-frame lookups are pointer reads, not map lookups. Legacy `screen.render` and `gpu.addTile` stay live until the last consumer migrates.

**Tech Stack:** Haxe / Heaps / HashLink. Build: `haxe build.hxml`. No test framework — verification per slice is `haxe build.hxml` + `./haxecraft.hl` and a side-by-side eyeball check against the legacy build for the migrated UI region.

---

## Slice Order (low → high risk)

1. **HUD heart** (slice 1) — 2 sprites, 2 palettes, single render loop. Smallest scope, recent palette restoration commits prove the colors are well-known.
2. **HUD stamina** — same uiSheet, same shape as hearts.
3. **HUD hotbar slot backgrounds + black HUD strip** — same sprite address as heart, different palettes.
4. **Item icons** — items sheet, many sprites, but each is a static lookup.
5. **Tile rendering** — terrain sheet, highest volume; uses many palette permutations and animation frames.
6. **Player + monster animations** — animation frames + composite (head/body/active item).
7. **Font / text drawing** — last; per-glyph rendering hits the hottest path.
8. **Retire legacy** — remove `Screen.render`, `GpuRenderer.addTile`, magic-number tile constants.

This plan covers **slice 1 only**. Slices 2+ are scoped after slice 1 lands and we see the real cost / surprises.

---

## File Structure (slice 1)

**Create:**
- `res/atlases/ui.json` — UI atlas manifest

**Modify:**
- `src/game/Game.hx` — load ui.json into the existing registry; cache `HEART_FULL` / `HEART_EMPTY` SpriteIds; replace heart render loop; drop the smoke draw of `TEST_TILE_A`.

---

### Task 1: UI atlas manifest

**Files:**
- Create: `res/atlases/ui.json`

The legacy heart renders at `tile = 0 + 12 * 32` against `uiSheet` with `offY = 6` — that means the source pixel row is `(tile >> 5) - offY = 12 - 6 = 6`, col = 0. So in the raw sprites_ui.png (32 columns × 32 rows of 8×8 sprites) the heart sits at col 0, row 6. The legacy palettes for heart-full and heart-empty are taken straight from `Game.renderGui`:

- full:  `Color.get(0, 200, 500, 533)`
- empty: `Color.get(0, 100, 0, 0)`

- [ ] **Step 1: Create ui.json**

```json
{
  "atlases": [
    {
      "name": "ui",
      "image": "sprites/sprites_ui.png",
      "sheets": [
        { "name": "ui_8", "x": 0, "y": 0, "spriteW": 8, "spriteH": 8, "cols": 32, "rows": 32 }
      ]
    }
  ],
  "palettes": {
    "PAL_HEART_FULL":  [0, 200, 500, 533],
    "PAL_HEART_EMPTY": [0, 100, 0, 0]
  },
  "sprites": {
    "HEART_FULL":  { "sheet": "ui_8", "col": 0, "row": 6, "color": "PAL_HEART_FULL" },
    "HEART_EMPTY": { "sheet": "ui_8", "col": 0, "row": 6, "color": "PAL_HEART_EMPTY" }
  }
}
```

- [ ] **Step 2: Load ui.json from Game.init**

In `src/game/Game.hx`, after the existing `AtlasLoader.loadManifest("atlases/test.json", spriteRegistry)` call, add:

```haxe
AtlasLoader.loadManifest("atlases/ui.json", spriteRegistry);
```

- [ ] **Step 3: Build**

Run: `haxe build.hxml`
Expected: clean. `Game.init` smoke trace should now report `palettes=3` (PAL_TEST + PAL_HEART_FULL + PAL_HEART_EMPTY) and `sprites=` count rises by 2.

- [ ] **Step 4: Commit**

```bash
git add res/atlases/ui.json src/game/Game.hx
git commit -m "feat(atlas): UI manifest — heart sprite + palettes"
```

---

### Task 2: Migrate heart render loop

**Files:**
- Modify: `src/game/Game.hx`

Cache the two SpriteIds at end of `Game.init` so the per-frame loop is a pointer read, not a map lookup. Then swap the two `screen.render(...)` calls in the heart loop for `screen.renderSprite(...)`.

- [ ] **Step 1: Add cached fields**

After the existing `public var spriteRegistry:SpriteRegistry;` add:

```haxe
var heartFullId:engine.gfx.SpriteId;
var heartEmptyId:engine.gfx.SpriteId;
```

- [ ] **Step 2: Resolve ids after manifest load in init**

After both `AtlasLoader.loadManifest` calls (and before `resetGame()`):

```haxe
heartFullId = spriteRegistry.get("HEART_FULL");
heartEmptyId = spriteRegistry.get("HEART_EMPTY");
```

- [ ] **Step 3: Swap heart render calls**

In `Game.renderGui()`, replace:

```haxe
if (i < player.health)
    screen.render(i * 8, screen.h - 16, 0 + 12 * 32, Color.get(0, 200, 500, 533), 0);
else
    screen.render(i * 8, screen.h - 16, 0 + 12 * 32, Color.get(0, 100, 0, 0), 0);
```

with:

```haxe
screen.renderSprite(i * 8, screen.h - 16, i < player.health ? heartFullId : heartEmptyId);
```

- [ ] **Step 4: Build and run**

Run: `haxe build.hxml && ./haxecraft.hl`
Expected: hearts render identically to legacy — full hearts red/dark-red, empty hearts dark-red outline. Compare against the previous build screenshot. Stamina, hotbar, and everything else stays untouched.

- [ ] **Step 5: Commit**

```bash
git add src/game/Game.hx
git commit -m "feat(game): migrate HUD hearts to atlas render path"
```

---

### Task 3: Drop the smoke draw

**Files:**
- Modify: `src/game/Game.hx`

The atlas path now has a real consumer. The `TEST_TILE_A` draw at (4, 4) is dead weight and visually distracting.

- [ ] **Step 1: Remove the smoke draw block**

Delete from `Game.renderFrame()`:

```haxe
// SMOKE: atlas render path — remove once a real consumer migrates.
if (spriteRegistry != null) {
    screen.renderSprite(4, 4, spriteRegistry.get("TEST_TILE_A"));
}
```

Keep the trace in `Game.init` and the `test.json` manifest — they still serve as registry-load smoke.

- [ ] **Step 2: Build and run**

Run: `haxe build.hxml && ./haxecraft.hl`
Expected: hearts still render correctly. The 8×8 placeholder square at (4, 4) is gone.

- [ ] **Step 3: Commit**

```bash
git add src/game/Game.hx
git commit -m "chore(game): drop TEST_TILE_A smoke draw — heart migration covers it"
```

---

## Slice 2 — stamina, hotbar slot bg, black HUD strip (LANDED)

Same uiSheet. Six sprites, six palettes, all reusing the heart/bolt source addresses with distinct palettes:

- `HUD_BG_BLACK` (heart address, all-zero palette) — replaces the 20×2 black-strip stamp.
- `STAMINA_FULL` / `STAMINA_LOW` / `STAMINA_FLASH_HI` (bolt address, three palettes) — replaces the stamina state machine.
- `HOTBAR_SLOT_SELECTED` / `HOTBAR_SLOT_UNSELECTED` (heart address, two palettes) — replaces the slot-background loop.

Touched: `res/atlases/ui.json` (palettes + sprites), `src/game/Game.hx` (cached SpriteIds, replaced four `screen.render` call sites). Verified visually: identical to legacy, including stamina-recharge flash.

## Out of Scope (deferred to slice 3+)

- Active-item corner indicators (use `screen.colorSheet` = icons.png — needs its own atlas manifest)
- Hotbar number labels + item count text (font glyph migration)
- Item icons, tile rendering, player/monster animations
- Retiring `Screen.render` and `GpuRenderer.addTile`
- Removing the placeholder `res/atlases/test.{png,json}` and the `Game.init` atlas-smoke trace
