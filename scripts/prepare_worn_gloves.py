"""Fit the two Figma mittens to the paws in the original full-resolution pose."""
import json
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1] / "KanshanApp/Resources"
ART = ROOT / "Art"
NAME = "character_wearing_gloves"
SCALE = 4
PADDING = 6


def main():
    body = Image.open(ART / "character_standing_tall.png").convert("RGBA")
    body = body.resize((153 * SCALE, 280 * SCALE), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (body.width + 2 * PADDING * SCALE, body.height))
    canvas.alpha_composite(body, (PADDING * SCALE, 0))
    pair = Image.open(ART / "outfit_gloves.png").convert("RGBA")

    # Independent bounds preserve each mitten's original thumb and cuff.
    # Centers are measured on the standing silhouette at 280 points tall.
    fittings = (
        ((49, 253, 622, 1006), 173, 34, (16.3, 186.5)),
        ((624, 254, 1205, 1014), 190, 29, (141.8, 187.8)),
    )
    for bounds, angle, width, center in fittings:
        mitten = pair.crop(bounds)
        scale_factor = width * SCALE / mitten.width
        mitten = mitten.rotate(angle, Image.Resampling.BICUBIC, expand=True)
        silhouette = mitten.getchannel("A").point(lambda alpha: 255 if alpha >= 8 else 0)
        mitten = mitten.crop(silhouette.getbbox())
        size = tuple(round(dimension * scale_factor) for dimension in mitten.size)
        mitten = mitten.resize(size, Image.Resampling.LANCZOS)
        x = round((center[0] + PADDING) * SCALE - mitten.width / 2)
        y = round(center[1] * SCALE - mitten.height / 2)
        canvas.alpha_composite(mitten, (x, y))

    destination = ROOT / "Assets.xcassets" / f"{NAME}.imageset"
    destination.mkdir(exist_ok=True)
    canvas.save(destination / f"{NAME}.png", optimize=True)
    catalog = {
        "images": [{"filename": f"{NAME}.png", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
    }
    (destination / "Contents.json").write_text(json.dumps(catalog, indent=2) + "\n")


if __name__ == "__main__":
    main()
