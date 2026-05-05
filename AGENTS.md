# Repository Guidelines

## Project Structure & Module Organization

Haxecraft is a Haxe game built for HashLink. Source code lives in `src/`, with reusable engine code under `src/engine/` and game-specific systems under `src/game/`. The game modules are grouped by responsibility: `combat/`, `core/`, `exploration/`, `level/`, `render/`, and `screen/`.

Runtime assets are stored in `res/`. Sprite sheets and source art are in `res/sprites/` and `res/assets/`; sounds are in `res/sounds/`; atlas metadata is in `res/atlases/`. Planning notes and design documents belong in `docs/`. Generated build output such as `haxecraft.hl`, native binaries, `out/`, and `*.hdll` files should remain uncommitted.

## Build, Test, and Development Commands

- `haxe build.hxml`: builds the HashLink bytecode target `haxecraft.hl` using the project libraries and `src/` class path.
- `./run.sh`: builds `haxecraft.hl` if missing, then launches it with `hl`.
- `./build_macos.sh`: macOS-only native build through HashLink/C; use for standalone binaries rather than quick iteration.

The project depends on Haxe libraries declared in `build.hxml`: `heaps`, `hlsdl`, `hlopenal`, `haxeui-core`, and `haxeui-heaps`.

## Coding Style & Naming Conventions

Use the existing Haxe style: tabs for indentation, braces on the same line, and short, explicit method names. Types and files use PascalCase (`BattleScene.hx`, `SpriteRegistry.hx`), while fields, locals, and functions use lower camel case. Keep modules narrowly scoped to their package; engine utilities should not depend on game-specific classes.

Resource paths should match `res/README.md`, for example `sprites/sprites_ui.png` via `hxd.Res.load("sprites/<file>.png")` and sounds via `hxd.Res.loader.loadCache("sounds/<file>.wav", hxd.res.Sound)`.

## Testing Guidelines

No automated test framework is currently present. Before submitting changes, run `haxe build.hxml` to catch compiler errors. For behavior changes, run `./run.sh` and manually exercise the affected screen or system, such as combat turn flow, exploration movement, or debug menus. Add focused tests only if a Haxe test harness is introduced in the same change.

## Commit & Pull Request Guidelines

Recent history uses concise, imperative or descriptive commits with optional scope prefixes, such as `combat: explicit user-controlled end-of-unit-turn (E)` and `fix(debugmenu): bind F10 / F3 through InputHandler`. Follow that pattern: identify the subsystem, then state the behavior changed.

Pull requests should include a short summary, manual verification steps, and any asset or save-data impact. Include screenshots or short recordings for visible UI, rendering, or sprite changes. Link related issues or design notes when applicable.

