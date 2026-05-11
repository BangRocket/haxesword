#!/usr/bin/env python3
# /// script
# requires-python = ">=3.10"
# dependencies = [
#     "Pillow>=10",
# ]
# ///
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


# ---------- name (interactive) ----------------------------------------------

def cmd_name(args: argparse.Namespace) -> int:
    # Lazy-import Tk so the static subcommands keep working if Tk is broken.
    try:
        import tkinter as tk
        from tkinter import messagebox
        from PIL import ImageTk
    except ImportError as e:
        sys.stderr.write(f"tkinter / PIL.ImageTk not available: {e}\n")
        return 1

    png_path = Path(args.png).resolve()
    atlas_path = Path(args.atlas).resolve()
    tile = args.tile_size

    if not png_path.is_file():
        sys.stderr.write(f"png not found: {png_path}\n")
        return 1
    if not atlas_path.is_file():
        sys.stderr.write(f"atlas not found: {atlas_path}\n")
        return 1

    # Atlas image paths are relative to `res/` (where hxd.Res reads). The
    # atlas JSON lives at `res/atlases/<name>.json` so res_root is its parent's parent.
    res_root = atlas_path.parent.parent
    rel_png = _try_relative(png_path, res_root)

    atlas = _AtlasDoc(atlas_path)
    sheet_name = args.sheet
    if sheet_name is None:
        sheet_name = atlas.find_sheet_for_image(rel_png)
        if sheet_name is None:
            sys.stderr.write(
                f"no atlas entry references image '{rel_png}'.\n"
                f"add one to {atlas_path} or pass --sheet <existing-name>.\n"
            )
            return 1

    src_img = Image.open(png_path).convert("RGBA")
    cols = src_img.width // tile
    rows = src_img.height // tile
    if cols == 0 or rows == 0:
        sys.stderr.write(
            f"image {png_path} ({src_img.width}x{src_img.height}) too small for tile size {tile}\n"
        )
        return 1

    app = _NamerApp(
        tk, ImageTk,
        src_img=src_img,
        atlas=atlas,
        sheet_name=sheet_name,
        tile=tile,
        cols=cols,
        rows=rows,
        title=f"atlas namer — {png_path.name} → {atlas_path.name}",
    )
    app.run()
    return 0


class _AtlasDoc:
    """Load, mutate, and re-save an atlas JSON while preserving indentation."""

    def __init__(self, path: Path):
        self.path = path
        text = path.read_text()
        self._data = json.loads(text)
        # Sniff indentation: tabs if any line starts with tab, else 2 spaces.
        self._indent = "\t" if any(
            line.startswith("\t") for line in text.splitlines()
        ) else 2
        if "sprites" not in self._data:
            self._data["sprites"] = {}

    def find_sheet_for_image(self, rel_image: str) -> str | None:
        for atlas in self._data.get("atlases", []):
            if atlas.get("image") == rel_image and atlas.get("sheets"):
                return atlas["sheets"][0]["name"]
        return None

    @property
    def sprites(self) -> dict:
        return self._data["sprites"]

    def names_at(self, sheet: str, col: int, row: int) -> list[str]:
        out = []
        for name, entry in self._data.get("sprites", {}).items():
            if entry.get("sheet") != sheet:
                continue
            if entry.get("col") == col and entry.get("row") == row:
                out.append(name)
        return out

    def set_sprite(self, name: str, sheet: str, col: int, row: int) -> None:
        self._data["sprites"][name] = {"sheet": sheet, "col": col, "row": row}

    def remove_sprite(self, name: str) -> None:
        self._data["sprites"].pop(name, None)

    def save(self) -> None:
        self.path.write_text(
            json.dumps(self._data, indent=self._indent) + "\n"
        )


class _NamerApp:
    """Tkinter window: click a cell, type a name, save to atlas."""

    GRID_COLOR = "#ff4040"
    NAMED_OUTLINE = "#40c060"
    SELECTED_OUTLINE = "#ffd040"

    def __init__(
        self,
        tk_mod,
        imagetk_mod,
        *,
        src_img: Image.Image,
        atlas: "_AtlasDoc",
        sheet_name: str,
        tile: int,
        cols: int,
        rows: int,
        title: str,
    ):
        self.tk = tk_mod
        self.imagetk = imagetk_mod
        self.src_img = src_img
        self.atlas = atlas
        self.sheet_name = sheet_name
        self.tile = tile
        self.cols = cols
        self.rows = rows

        self.selected: tuple[int, int] | None = None

        self.root = tk_mod.Tk()
        self.root.title(title)
        self._build_ui()
        self._refresh_canvas()
        self._refresh_names_list()

    def _build_ui(self) -> None:
        tk = self.tk
        main = tk.Frame(self.root)
        main.pack(fill=tk.BOTH, expand=True)

        # Left: image canvas. Scrolling for large sheets.
        canvas_frame = tk.Frame(main)
        canvas_frame.pack(side=tk.LEFT, fill=tk.BOTH, expand=True)

        self.canvas = tk.Canvas(
            canvas_frame,
            width=min(self.src_img.width, 1200),
            height=min(self.src_img.height, 800),
            bg="#202028",
            highlightthickness=0,
        )
        hbar = tk.Scrollbar(canvas_frame, orient=tk.HORIZONTAL, command=self.canvas.xview)
        vbar = tk.Scrollbar(canvas_frame, orient=tk.VERTICAL, command=self.canvas.yview)
        self.canvas.configure(xscrollcommand=hbar.set, yscrollcommand=vbar.set)
        self.canvas.configure(scrollregion=(0, 0, self.src_img.width, self.src_img.height))
        hbar.pack(side=tk.BOTTOM, fill=tk.X)
        vbar.pack(side=tk.RIGHT, fill=tk.Y)
        self.canvas.pack(side=tk.LEFT, fill=tk.BOTH, expand=True)
        self.canvas.bind("<Button-1>", self._on_left_click)
        self.canvas.bind("<Button-2>", self._on_right_click)
        self.canvas.bind("<Button-3>", self._on_right_click)  # X11/Linux right click

        # Right: sidebar.
        side = tk.Frame(main, padx=8, pady=8)
        side.pack(side=tk.RIGHT, fill=tk.Y)

        tk.Label(side, text=f"sheet: {self.sheet_name}", anchor="w").pack(fill=tk.X)
        tk.Label(side, text=f"atlas: {self.atlas.path.name}", anchor="w").pack(fill=tk.X)
        tk.Label(side, text=f"tile: {self.tile}px ({self.cols}×{self.rows})", anchor="w").pack(fill=tk.X)

        tk.Frame(side, height=8).pack()
        self.selection_label = tk.Label(side, text="(no cell selected)", anchor="w")
        self.selection_label.pack(fill=tk.X)

        self.existing_label = tk.Label(side, text="", anchor="w", fg="#a0a0a0")
        self.existing_label.pack(fill=tk.X)

        tk.Frame(side, height=8).pack()
        tk.Label(side, text="name:", anchor="w").pack(fill=tk.X)
        self.name_var = tk.StringVar()
        self.name_entry = tk.Entry(side, textvariable=self.name_var, width=28)
        self.name_entry.pack(fill=tk.X)
        self.name_entry.bind("<Return>", self._on_save)

        btn_row = tk.Frame(side)
        btn_row.pack(fill=tk.X, pady=4)
        tk.Button(btn_row, text="Save (Enter)", command=self._on_save).pack(side=tk.LEFT)
        tk.Button(btn_row, text="Delete at cell", command=self._on_delete_at_cell).pack(side=tk.LEFT, padx=4)

        tk.Label(side, text="Right-click a cell to clear its names.", fg="#808080", wraplength=240, justify=tk.LEFT).pack(fill=tk.X, pady=(8, 0))

        tk.Frame(side, height=12).pack()
        tk.Label(side, text="named sprites in this sheet:", anchor="w").pack(fill=tk.X)
        list_frame = tk.Frame(side)
        list_frame.pack(fill=tk.BOTH, expand=True)
        self.names_list = tk.Listbox(list_frame, height=20, width=32, exportselection=False)
        ybar = tk.Scrollbar(list_frame, orient=tk.VERTICAL, command=self.names_list.yview)
        self.names_list.configure(yscrollcommand=ybar.set)
        ybar.pack(side=tk.RIGHT, fill=tk.Y)
        self.names_list.pack(side=tk.LEFT, fill=tk.BOTH, expand=True)
        self.names_list.bind("<<ListboxSelect>>", self._on_list_select)

    def run(self) -> None:
        self.root.mainloop()

    # ---- event handlers ----

    def _on_left_click(self, event) -> None:
        cx = int(self.canvas.canvasx(event.x))
        cy = int(self.canvas.canvasy(event.y))
        col = cx // self.tile
        row = cy // self.tile
        if 0 <= col < self.cols and 0 <= row < self.rows:
            self._select(col, row)

    def _on_right_click(self, event) -> None:
        cx = int(self.canvas.canvasx(event.x))
        cy = int(self.canvas.canvasy(event.y))
        col = cx // self.tile
        row = cy // self.tile
        if 0 <= col < self.cols and 0 <= row < self.rows:
            self._select(col, row)
            self._on_delete_at_cell()

    def _on_save(self, event=None) -> None:
        if self.selected is None:
            return
        col, row = self.selected
        name = self.name_var.get().strip()
        if not name:
            return
        self.atlas.set_sprite(name, self.sheet_name, col, row)
        self.atlas.save()
        self.name_var.set("")
        self._refresh_canvas()
        self._refresh_names_list()
        self._refresh_selection_text()

    def _on_delete_at_cell(self) -> None:
        if self.selected is None:
            return
        col, row = self.selected
        names = self.atlas.names_at(self.sheet_name, col, row)
        if not names:
            return
        for name in names:
            self.atlas.remove_sprite(name)
        self.atlas.save()
        self._refresh_canvas()
        self._refresh_names_list()
        self._refresh_selection_text()

    def _on_list_select(self, event) -> None:
        sel = self.names_list.curselection()
        if not sel:
            return
        line = self.names_list.get(sel[0])
        # Format: "name  (col, row)" — parse coords back out.
        try:
            tail = line.rsplit("(", 1)[1].rstrip(")")
            col_s, row_s = tail.split(",")
            self._select(int(col_s.strip()), int(row_s.strip()))
        except (IndexError, ValueError):
            pass

    # ---- rendering ----

    def _select(self, col: int, row: int) -> None:
        self.selected = (col, row)
        self._refresh_canvas()
        self._refresh_selection_text()
        existing = self.atlas.names_at(self.sheet_name, col, row)
        # If exactly one existing name, pre-fill the entry so it can be
        # overwritten in place. If multiple, show first; user can clear.
        self.name_var.set(existing[0] if existing else "")
        self.name_entry.focus_set()
        self.name_entry.selection_range(0, "end")

    def _refresh_selection_text(self) -> None:
        if self.selected is None:
            self.selection_label.config(text="(no cell selected)")
            self.existing_label.config(text="")
            return
        col, row = self.selected
        self.selection_label.config(text=f"selected: ({col}, {row})")
        existing = self.atlas.names_at(self.sheet_name, col, row)
        if existing:
            self.existing_label.config(text="existing: " + ", ".join(existing))
        else:
            self.existing_label.config(text="(no name yet)")

    def _refresh_canvas(self) -> None:
        # Composite the source image with grid + highlights into a PIL image,
        # then push to Tk. This is simpler than maintaining a swarm of canvas
        # primitives and re-creating PhotoImage on every change is fine for
        # human-paced interaction.
        img = self.src_img.copy()
        draw = ImageDraw.Draw(img)
        # Grid.
        for c in range(self.cols + 1):
            x = c * self.tile
            draw.line([(x, 0), (x, img.height)], fill=(255, 64, 64, 200), width=1)
        for r in range(self.rows + 1):
            y = r * self.tile
            draw.line([(0, y), (img.width, y)], fill=(255, 64, 64, 200), width=1)
        # Highlight already-named cells.
        for entry in self.atlas.sprites.values():
            if entry.get("sheet") != self.sheet_name:
                continue
            if "col" not in entry or "row" not in entry:
                continue
            c, r = entry["col"], entry["row"]
            x = c * self.tile
            y = r * self.tile
            draw.rectangle(
                [(x, y), (x + self.tile - 1, y + self.tile - 1)],
                outline=(64, 192, 96, 255), width=2,
            )
        # Highlight the currently selected cell.
        if self.selected is not None:
            c, r = self.selected
            x = c * self.tile
            y = r * self.tile
            draw.rectangle(
                [(x, y), (x + self.tile - 1, y + self.tile - 1)],
                outline=(255, 208, 64, 255), width=3,
            )
        # Coordinate labels in each cell (small).
        font = _load_font(max(9, self.tile // 8))
        for c in range(self.cols):
            for r in range(self.rows):
                label = f"{c},{r}"
                _draw_outlined_pil(draw, c * self.tile + 2, r * self.tile + 2, label, font)
        self._photo = self.imagetk.PhotoImage(img)
        self.canvas.delete("all")
        self.canvas.create_image(0, 0, anchor="nw", image=self._photo)

    def _refresh_names_list(self) -> None:
        self.names_list.delete(0, "end")
        # Sort by (row, col) to make geometry of the sheet easy to scan.
        entries = []
        for name, entry in self.atlas.sprites.items():
            if entry.get("sheet") != self.sheet_name:
                continue
            if "col" not in entry or "row" not in entry:
                continue
            entries.append((entry["row"], entry["col"], name))
        entries.sort()
        for row, col, name in entries:
            self.names_list.insert("end", f"{name}  ({col}, {row})")


def _draw_outlined_pil(draw, x: int, y: int, text: str, font) -> None:
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            if dx == 0 and dy == 0:
                continue
            draw.text((x + dx, y + dy), text, font=font, fill=(0, 0, 0, 255))
    draw.text((x, y), text, font=font, fill=(255, 255, 255, 255))


def _try_relative(target: Path, root: Path) -> str:
    try:
        return target.relative_to(root).as_posix()
    except ValueError:
        return str(target)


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

    name = sub.add_parser(
        "name", help="Interactive: click a cell, type a name, save to atlas"
    )
    name.add_argument("png", help="Tilesheet PNG to annotate")
    name.add_argument("atlas", help="Atlas JSON to write into")
    name.add_argument(
        "--tile-size", type=int, default=DEFAULT_TILE,
        help=f"Cell pixel size (default: {DEFAULT_TILE})",
    )
    name.add_argument(
        "--sheet", help="Atlas sheet name (default: first sheet referencing this PNG)"
    )
    name.set_defaults(func=cmd_name)

    args = parser.parse_args(list(argv) if argv is not None else None)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
