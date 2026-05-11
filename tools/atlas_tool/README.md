# atlas_tool

Two helpers for authoring `res/atlases/*.json`:

- `overlay` — burn red grid lines + `(col,row)` labels onto a tilesheet PNG so you can read coordinates by eye.
- `preview` — render a labeled montage of every named sprite in an atlas JSON, to verify each key resolves to the cell you expect.

## Requires

Python 3.10+ and [Pillow](https://pillow.readthedocs.io/):

```bash
pip install --user Pillow
```

## Usage

```bash
# Grid overlay (default tile size 64; output beside source as *.labeled.png).
python3 tools/atlas_tool/atlas_tool.py overlay \
  res/sprites/tiny_swords/Tileset/Tilemap_color1.png

# Different tile size:
python3 tools/atlas_tool/atlas_tool.py overlay \
  some_image.png --tile-size 32

# Custom output:
python3 tools/atlas_tool/atlas_tool.py overlay \
  some_image.png --output /tmp/labeled.png

# Preview every named sprite in an atlas JSON.
python3 tools/atlas_tool/atlas_tool.py preview res/atlases/terrain.json
# Writes res/atlases/terrain.preview.png with each sprite labeled.
```

## How `preview` resolves image paths

Atlas JSON image paths are relative to the project's `res/` directory (where `hxd.Res` looks). The tool assumes the atlas JSON lives at `res/atlases/<name>.json` and resolves `image` paths against `res/`. If your atlas lives elsewhere, the tool will not find its images.

## Limitations

- Only renders sprites with `col`/`row` (or `frames`, in which case the first frame is shown). Composites and palette-tinted entries are skipped.
- Doesn't validate the atlas JSON beyond what's needed to render. A separate validator would be a small follow-up.
