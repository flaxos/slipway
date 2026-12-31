#!/usr/bin/env python3
"""Assembles the 2x2 Sprint G4 4-Biome Regional Showcase Sheet from native 1280x720 captures."""
import os
from PIL import Image, ImageDraw, ImageFont

EVIDENCE_DIR = os.path.join(os.path.dirname(__file__), "..", "docs", "evidence", "g4-regional-art")
PANELS = [
    ("g4-01-sunbreak-shoals.png", "SUNBREAK SHOALS · Golden Sandbar, Bazaar Stalls & Pontoon Crew"),
    ("g4-02-caldera-hot-springs.png", "CALDERA HOT SPRINGS · Solstice Silk Sky-Hub, Steam Plumes & Fleet"),
    ("g4-03-red-arch-pirate-reef.png", "RED-ARCH PIRATE REEF · Deadman's Arch, Corsair Brig & Lantern Cove"),
    ("g4-04-cloud-deck-citadel.png", "CLOUD-DECK CITADEL · Highspire 550m Crown, Cloud Sea & Patrol Wings"),
]

def main() -> None:
    cw, ch = 640, 360
    pad, hdr = 16, 44
    sheet = Image.new("RGB", (cw * 2 + pad * 3, (ch + 32) * 2 + hdr + pad * 3), (22, 26, 30))
    draw = ImageDraw.Draw(sheet)
    try:
        font_h = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
        font_l = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 14)
    except OSError:
        font_h = ImageFont.load_default()
        font_l = ImageFont.load_default()

    draw.text((pad, 12), "SLIPWAY & SPIRE · SPRINT G4 · 4 GRAND BIOMES REGIONAL ART PASS (RTX 3060 FORWARD+)", fill=(242, 200, 118), font=font_h)
    for idx, (fname, title) in enumerate(PANELS):
        col = idx % 2
        row = idx // 2
        x = pad + col * (cw + pad)
        y = hdr + pad + row * (ch + 32 + pad)
        path = os.path.join(EVIDENCE_DIR, fname)
        if os.path.exists(path):
            im = Image.open(path).convert("RGB").resize((cw, ch), Image.Resampling.LANCZOS)
            sheet.paste(im, (x, y))
        draw.rectangle([x, y + ch, x + cw, y + ch + 28], fill=(32, 38, 44), outline=(188, 146, 78))
        draw.text((x + 10, y + ch + 6), title, fill=(242, 232, 206), font=font_l)

    out_path = os.path.join(EVIDENCE_DIR, "g4-4biome-showcase-sheet.png")
    sheet.save(out_path)
    print("Saved", out_path, sheet.size)

if __name__ == "__main__":
    main()
