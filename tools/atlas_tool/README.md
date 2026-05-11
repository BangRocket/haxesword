# atlas_tool

Three helpers for authoring `res/atlases/*.json`:

- `overlay` — burn red grid lines + `(col,row)` labels onto a tilesheet PNG so you can read coordinates by eye.
- `preview` — render a labeled montage of every named sprite in an atlas JSON, to verify each key resolves to the cell you expect.
- `name` — interactive Tk window: click a cell, type a name, save to the atlas JSON.

## Requires

Python 3.9+ and [Pillow](https://pillow.readthedocs.io/).

The script declares Pillow as a PEP-723 dependency, so [`uv`](https://docs.astral.sh/uv/) handles the setup automatically — nothing to install. If you'd rather use system Python, `pip install --user Pillow` works too.

### macOS + the `name` subcommand: Tkinter

The interactive `name` subcommand needs Tkinter. uv-managed Python builds and Homebrew's Python don't include Tk by default; **Apple's bundled `/usr/bin/python3` does**. The easy fix on macOS is to pin uv to Apple's Python:

```bash
uv run --python /usr/bin/python3 tools/atlas_tool/atlas_tool.py name ...
```

Or `alias atlas_tool='uv run --python /usr/bin/python3 tools/atlas_tool/atlas_tool.py'` if you'll run it often.

Alternatives if you don't want the Apple-Python pin:

- `brew install python-tk@3.13` (or the version matching your Homebrew Python).
- Install Python from python.org (bundles Tk).
- Use a uv-managed standalone Python from a Tk-enabled build: `uv python install 3.13` then `uv run --python 3.13 ...` (recent uv versions include Tk in standalone builds).

The other two subcommands (`overlay`, `preview`) don't need Tk and work with any Python.

## Usage

Replace `uv run` with `python3` if you're not using uv.

```bash
# Grid overlay (default tile size 64; output beside source as *.labeled.png).
uv run tools/atlas_tool/atlas_tool.py overlay \
  res/sprites/tiny_swords/Tileset/Tilemap_color1.png

# Different tile size:
uv run tools/atlas_tool/atlas_tool.py overlay \
  some_image.png --tile-size 32

# Custom output:
uv run tools/atlas_tool/atlas_tool.py overlay \
  some_image.png --output /tmp/labeled.png

# Preview every named sprite in an atlas JSON.
uv run tools/atlas_tool/atlas_tool.py preview res/atlases/terrain.json
# Writes res/atlases/terrain.preview.png with each sprite labeled.

# Interactive sprite naming (opens a Tk window):
uv run tools/atlas_tool/atlas_tool.py name \
  res/sprites/tiny_swords/Tileset/Tilemap_color1.png \
  res/atlases/terrain.json
```

## `name` window behavior

- Left pane shows the tilesheet with a red grid and `(col,row)` labels in each cell. Existing named cells get a green outline; the currently selected cell gets a yellow outline.
- Click a cell to select. The cell's existing names (if any) appear in the sidebar; the first pre-fills the entry field.
- Type a sprite name and press Enter (or click "Save"). The atlas JSON is rewritten immediately, preserving its indentation style.
- Right-click a cell (or click "Delete at cell") removes all named sprites pointing there. No confirm dialog — instant.
- Click an entry in the right-pane listbox to jump the selection to its cell.

The tool auto-detects which atlas sheet to write into based on the PNG you opened (first sheet whose atlas entry references that image). Use `--sheet <name>` to override if your atlas has multiple sheets backed by the same image.

## How `preview` resolves image paths

Atlas JSON image paths are relative to the project's `res/` directory (where `hxd.Res` looks). The tool assumes the atlas JSON lives at `res/atlases/<name>.json` and resolves `image` paths against `res/`. If your atlas lives elsewhere, the tool will not find its images.

## Limitations

- Only renders sprites with `col`/`row` (or `frames`, in which case the first frame is shown). Composites and palette-tinted entries are skipped.
- Doesn't validate the atlas JSON beyond what's needed to render. A separate validator would be a small follow-up.
