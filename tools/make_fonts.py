#!/usr/bin/env python3
"""Cuts Lora (SIL Open Font License) down to the book faces this app embeds, and writes
desktop/fonts.blood. Needs fonttools. Usage: make_fonts.py Lora-Variable.ttf Lora-Italic-Variable.ttf

Lora's name is reserved by its licence, so the changed fonts are called "Rreader Serif"."""
import base64, io, sys
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

root = Path(__file__).resolve().parent.parent
RANGES = [(0x20, 0x7E), (0xA0, 0x17F), (0x218, 0x21B), (0x2C6, 0x2DD), (0x300, 0x304), (0x400, 0x45F),
          (0x2010, 0x2027), (0x202F, 0x203A), (0x2044, 0x2044), (0x20AC, 0x20AC), (0x2116, 0x2122), (0x2212, 0x2212)]
unicodes = [u for a, b in RANGES for u in range(a, b + 1)]

def cut(path, weight, style):
    font = instancer.instantiateVariableFont(TTFont(path), {"wght": weight})
    opts = subset.Options()
    opts.layout_features = ["kern", "liga", "mark", "mkmk", "ccmp", "locl"]
    opts.hinting = False
    opts.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14]
    s = subset.Subsetter(opts)
    s.populate(unicodes=unicodes)
    s.subset(font)
    for r in font["name"].names:
        new = {1: "Rreader Serif", 2: style, 3: f"Rreader Serif {style}", 4: f"Rreader Serif {style}", 6: f"RreaderSerif-{style}"}.get(r.nameID)
        if new:
            r.string = new
    out = io.BytesIO()
    font.save(out)
    return out.getvalue()

faces = [("REGULAR", cut(sys.argv[1], 400, "Regular")), ("ITALIC", cut(sys.argv[2], 400, "Italic")), ("BOLD", cut(sys.argv[1], 700, "Bold"))]
text = '/// The book faces, as base64. Written by tools/make_fonts.py; do not edit.\n/// "Rreader Serif" is cut from Lora, under the SIL Open Font License: see assets/OFL.txt.\nnamespace desktop.fonts\n'
for name, data in faces:
    print(name, len(data))
    text += f'\npub const {name}: str = "{base64.b64encode(data).decode()}"\n'
for name, data in faces:
    out = root / "android" / "assets" / "fonts"
    out.mkdir(parents=True, exist_ok=True)
    (out / f"{name.lower()}.ttf").write_bytes(data)
(root / "desktop" / "fonts.blood").write_text(text)
