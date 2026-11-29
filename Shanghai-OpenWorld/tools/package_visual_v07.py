"""Build the matched-camera sheet and archive the genuine V0.7 Godot frames."""
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

from PIL import Image, ImageDraw, ImageFont

workspace = Path(__file__).resolve().parents[1]
release = workspace / 'builds/v0.7'
captures = release / 'screenshots'
data = json.loads((captures / 'metrics.json').read_text())
assert len(data) == 13
assert [r['camera_y'] for r in data if r['id'].startswith(('09-', '10-'))] == [500.0, 1000.0]
previous = workspace / 'builds/v0.4/screenshots/05-street.png'
panels = [
    ('V0.4.0 · Previous', previous),
    ('V0.7.0 · High', captures / '12-matched-standard.png'),
    ('V0.7.0 · Photorealistic Ultra', captures / '12-matched-ultra.png'),
]
width, height, gap = 506, 285, 18
sheet = Image.new('RGB', (width * 3 + gap * 4, 385), '#14232d')
ink = ImageDraw.Draw(sheet)
font_path = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
tag_font = ImageFont.truetype(font_path, 19)
title = ImageFont.truetype(font_path, 25)
ink.text((gap, 14), 'Shanghai Open World  ·  Matched gameplay camera', font=title, fill='#eae9e0')
for index, (tag, frame) in enumerate(panels):
    x = gap + index * (width + gap)
    ink.text((x, 58), tag, font=tag_font, fill='#d9e4e3')
    with Image.open(frame) as image:
        sheet.paste(image.resize((width, height), Image.Resampling.LANCZOS), (x, 86))
comparison = release / 'V0.4-V0.7-comparison.png'
sheet.save(comparison)
output = release / 'Shanghai-OpenWorld-v0.7.0-screenshots.zip'
with ZipFile(output, 'w', compression=ZIP_DEFLATED, compresslevel=5) as bundle:
    for record in data:
        frame = captures / (record['id'] + '.png')
        with Image.open(frame) as image:
            assert image.size == (1024, 576)
        bundle.write(frame, 'engine/' + frame.name)
    bundle.write(captures / 'metrics.json', 'engine/metrics.json')
    bundle.write(comparison, comparison.name)
    bundle.write(previous, 'baseline/V0.4.0-05-street.png')
with ZipFile(output) as bundle:
    assert bundle.testzip() is None
print(output)
