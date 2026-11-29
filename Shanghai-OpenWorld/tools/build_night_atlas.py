#!/usr/bin/env python3
"""Source atlas for filtered facade lights. Python 3 and Pillow."""
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
rng = Random(8253)
image = Image.new("RGB", (512, 512))
draw = ImageDraw.Draw(image)
palette = [(130, 93, 55), (106, 105, 98), (76, 97, 116), (151, 129, 90), (101, 118, 131)]
for y in range(0, 512, 16):
    for x in range(0, 512, 16):
        if rng.random() > .22:
            continue
        intensity = rng.uniform(.40, 1.0)
        color = tuple(int(value * intensity) for value in rng.choice(palette))
        draw.rectangle((x+3, y+4, x+12, y+12), fill=color)
        draw.line((x+7, y+4, x+7, y+12), fill=tuple(int(value*.67) for value in color))
destination = root / "assets/textures/v08"
destination.mkdir(parents=True, exist_ok=True)
image.save(destination / "office_lights.png")
