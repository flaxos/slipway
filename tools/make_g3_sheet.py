#!/usr/bin/env python3
"""Assembles the 2x4 Sprint G3 Concept-Video vs Live Godot Side-by-Side Comparison Sheet."""
from PIL import Image, ImageDraw
import os

ROOT = "/home/flax/games/slipway-and-spire/docs/evidence/g3-bay-showcase"
PAIRS = [
    ("Beat 1 · Reef Salvage (0:02)", "ref/beat1_reef_salvage.png", "g3-01-beat1-reef-salvage.png"),
    ("Beat 2 · Living Drydock (0:06)", "ref/beat2_living_drydock.png", "g3-02-beat2-living-drydock.png"),
    ("Beat 3 · Aviator Tavern (0:10)", "ref/beat3_aviator_tavern.png", "g3-03-beat3-aviator-tavern.png"),
    ("Beat 4 · Sky Dirigible & Cliffs (0:14)", "ref/beat4_dirigible_arrival.png", "g3-04-beat4-dirigible-sky-scale.png"),
]

W, H = 640, 360
PAD = 16
HEADER = 56
ROW_H = H + 34
SHEET_W = W * 2 + PAD * 3
SHEET_H = HEADER + len(PAIRS) * ROW_H + PAD

sheet = Image.new("RGB", (SHEET_W, SHEET_H), (20, 23, 28))
draw = ImageDraw.Draw(sheet)

draw.text((PAD, 14), "SLIPWAY & SPIRE · SPRINT G3 CONCEPT-QUALITY BAY PASS (FORWARD+ RTX 3060)", fill=(242, 200, 116))
draw.text((PAD, 34), "LEFT: Concept Art Video North-Star Keyframes", fill=(191, 176, 144))
draw.text((W + PAD * 2, 34), "RIGHT: Live First Light Bay Build (Godot 4.4 Forward+ NPR)", fill=(78, 181, 159))

for idx, (label, left_rel, right_rel) in enumerate(PAIRS):
    y = HEADER + idx * ROW_H
    lp = os.path.join(ROOT, left_rel)
    rp = os.path.join(ROOT, right_rel)
    if os.path.exists(lp):
        li = Image.open(lp).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
        sheet.paste(li, (PAD, y))
    if os.path.exists(rp):
        ri = Image.open(rp).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
        sheet.paste(ri, (W + PAD * 2, y))
    draw.rectangle((PAD, y, PAD + W - 1, y + H - 1), outline=(122, 94, 50), width=2)
    draw.rectangle((W + PAD * 2, y, W * 2 + PAD * 2 - 1, y + H - 1), outline=(200, 150, 70), width=2)
    draw.text((PAD + 4, y + H + 8), label, fill=(242, 228, 198))

out_path = os.path.join(ROOT, "g3-concept-comparison-sheet.png")
sheet.save(out_path, "PNG")
print(f"Saved {out_path} ({SHEET_W}x{SHEET_H})")
