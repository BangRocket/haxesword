#!/usr/bin/env python3
"""Atlas builder helpers.

Two subcommands:

    overlay  Burn grid lines + (col,row) labels onto a tilesheet PNG so you
             can read coordinates by eye.
    preview  Render a labeled montage from an atlas JSON so you can verify
             that each named sprite key resolves to the cell you expect.

Both write a sibling output file (default suffix `.labeled.png` or
`.preview.png`) unless `--output` is given.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path
from typing import Iterable

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    sys.stderr.write(
        "PIL/Pillow is required. Install with: pip install --user Pillow\n"
    )
    sys.exit(1)


DEFAULT_TILE = 64
GRID_COLOR = (255, 64, 64, 220)
LABEL_FILL = (255, 255, 255, 255)
LABEL_OUTLINE = (0, 0, 0, 255)
MONTAGE_BG = (32, 32, 40, 255)
MONTAGE_LABEL = (240, 240, 240, 255)
PER_ROW = 6   # sprites per row in preview montage


# ---------- overlay ----------------------------------------------------------

def cmd_overlay(args: argparse.Namespace) -> int:
    src = Image.open(args.png).convert("RGBA")
    tile = args.tile_size
    if src.width % tile or src.height % tile:
        print(
            f"warning: {args.png} ({src.width}x{src.height}) not divisible by {tile}",
            file=sys.stderr,
        )
    cols = src.width // tile
    rows = src.height // tile
    out = src.copy()
    draw = ImageDraw.Draw(out)
    font = _load_font(max(10, tile // 6))

    # Grid lines.
    for c in range(cols + 1):
        x = c * tile
        draw.line([(x, 0), (x, src.height)], fill=GRID_COLOR, width=1)
    for r in range(rows + 1):
        y = r * tile
        draw.line([(0, y), (src.width, y)], fill=GRID_COLOR, width=1)

    # (col, row) label in each cell's top-left, outlined for legibility.
    for c in range(cols):
        for r in range(rows):
            _draw_outlined(draw, c * tile + 2, r * tile + 2, f"{c},{r}", font)

    out_path = args.output or _add_suffix(args.png, ".labeled.png")
    out.save(out_path)
    print(f"wrote {out_path}  ({cols}×{rows} cells of {tile}px)")
    return 0


# ---------- preview ----------------------------------------------------------

def cmd_preview(args: argparse.Namespace) -> int:
    atlas_path = Path(args.atlas)
    if not atlas_path.is_file():
        sys.stderr.write(f"atlas not found: {atlas_path}\n")
        return 1
    data = json.loads(atlas_path.read_text())

    # Atlas image paths in the JSON are relative to the project's `res/`
    # directory (because `hxd.Res.load` resolves there). The atlas JSON itself
    # lives at `res/atlases/<name>.json`, so go up one level.
    res_root = atlas_path.parent.parent

    sheets: dict[str, tuple[Image.Image, int, int, int, int]] = {}
    for atlas in data.get("atlases", []):
        img_path = res_root / atlas["image"]
        if not img_path.is_file():
            sys.stderr.write(f"missing image: {img_path}\n")
            return 1
        img = Image.open(img_path).convert("RGBA")
        for s in atlas["sheets"]:
            sheets[s["name"]] = (
                img,
                s["spriteW"],
                s["spriteH"],
                s.get("x", 0),
                s.get("y", 0),
            )

    sprites = []
    for name, entry in (data.get("sprites") or {}).items():
        if "frames" in entry:
            # Animation: show first frame.
            col, row = entry["frames"][0]
        elif "col" in entry and "row" in entry:
            col, row = entry["col"], entry["row"]
        else:
            continue
        sheet_name = entry["sheet"]
        if sheet_name not in sheets:
            sys.stderr.write(f"unknown sheet '{sheet_name}' for sprite '{name}'\n")
            continue
        img, sw, sh, ox, oy = sheets[sheet_name]
        x = ox + col * sw
        y = oy + row * sh
        if x + sw > img.width or y + sh > img.height:
            sys.stderr.write(
                f"sprite '{name}' at ({col},{row}) on '{sheet_name}' is out of bounds\n"
            )
            continue
        cropped = img.crop((x, y, x + sw, y + sh))
        sprites.append((name, cropped))

    if not sprites:
        sys.stderr.write("no sprites with col/row coordinates found\n")
        return 1

    pad = 8
    label_h = 16
    cell_w = max(s[1].width for s in sprites) + pad * 2
    cell_h = max(s[1].height for s in sprites) + label_h + pad * 2
    rows = (len(sprites) + PER_ROW - 1) // PER_ROW
    montage = Image.new(
        "RGBA", (cell_w * PER_ROW, cell_h * rows), MONTAGE_BG
    )
    draw = ImageDraw.Draw(montage)
    font = _load_font(11)

    for i, (name, sprite) in enumerate(sprites):
        col = i % PER_ROW
        row = i // PER_ROW
        x = col * cell_w + pad
        y = row * cell_h + pad
        montage.paste(sprite, (x, y), sprite)
        draw.text((x, y + sprite.height + 2), name, font=font, fill=MONTAGE_LABEL)

    out_path = args.output or _add_suffix(str(atlas_path), ".preview.png")
    montage.save(out_path)
    print(f"wrote {out_path}  ({len(sprites)} sprites across {rows} rows)")
    return 0


# ---------- helpers ----------------------------------------------------------

def _draw_outlined(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    text: str,
    font: ImageFont.ImageFont,
) -> None:
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            if dx == 0 and dy == 0:
                continue
            draw.text((x + dx, y + dy), text, font=font, fill=LABEL_OUTLINE)
    draw.text((x, y), text, font=font, fill=LABEL_FILL)


def _load_font(size: int) -> ImageFont.ImageFont:
    candidates = (
        "/System/Library/Fonts/Helvetica.ttc",
        "/System/Library/Fonts/Supplemental/Arial.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    )
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except OSError:
                continue
    return ImageFont.load_default()


def _add_suffix(path: str, suffix: str) -> str:
    p = Path(path)
    return str(p.with_suffix("")) + suffix


def main(argv: Iterable[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="atlas_tool", description="Tile atlas authoring helpers"
    )
    sub = parser.add_subparsers(dest="cmd", required=True)

    overlay = sub.add_parser(
        "overlay", help="Burn grid + (col,row) labels onto a tilesheet PNG"
    )
    overlay.add_argument("png", help="Source PNG")
    overlay.add_argument(
        "--tile-size", type=int, default=DEFAULT_TILE,
        help=f"Cell pixel size (default: {DEFAULT_TILE})",
    )
    overlay.add_argument(
        "--output", help="Output path (default: <input>.labeled.png)"
    )
    overlay.set_defaults(func=cmd_overlay)

    preview = sub.add_parser(
        "preview", help="Render a labeled sprite montage from atlas JSON"
    )
    preview.add_argument("atlas", help="Atlas JSON path")
    preview.add_argument(
        "--output", help="Output path (default: <atlas>.preview.png)"
    )
    preview.set_defaults(func=cmd_preview)

    args = parser.parse_args(list(argv) if argv is not None else None)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
