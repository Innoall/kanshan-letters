"""Fit the illustrated mittens to the wrists in the 36 original walking drawings."""
from math import atan, degrees
from pathlib import Path

import numpy as np
from PIL import Image

RESOURCES = Path(__file__).resolve().parents[1] / "KanshanApp/Resources"
ANIMATIONS = RESOURCES / "Animations"
TILE = 320

# Each product mitten is upside down relative to a resting arm. After turning
# the pair, the thumbs point inward and the cream cuffs sit above the fingers.
MITTENS = (
    ((49, 253, 622, 1006), 39, False),
    ((624, 254, 1205, 1014), 35, True),
)


def hand_pose(pixels, far):
    """Measure the distal arm axis from the dark ink in this individual cel."""
    x0, x1 = (202, 270) if far else (48, 160)
    dark = (pixels[:, :, :3].max(axis=2) < 136) & (pixels[:, :, 3] > 120)
    spans = {}
    for y in range(170, 240):
        xs = np.flatnonzero(dark[y, x0:x1]) + x0
        runs = np.split(xs, np.where(np.diff(xs) > 1)[0] + 1)
        # Excludes the nearby thin outline of the torso and tail.
        candidates = [run for run in runs if run.size > 6]
        if candidates:
            spans[y] = candidates[-1]

    center_y = max(spans) - 11
    if far:
        # The torso hides the inner edge of this wrist on the back swing.
        # Track its outer edge, then offset to the middle of the hand.
        edge = lambda y: spans[y][-1]
        center_x = edge(center_y) - 13
    else:
        edge = lambda y: spans[y].mean()
        center_x = edge(center_y)
    tilt = degrees(atan((edge(center_y) - edge(center_y - 24)) / 24))
    return center_x, center_y, tilt


def behind_torso(overlay, pixels):
    alpha = np.array(overlay.getchannel("A"))
    for y in np.flatnonzero(alpha.any(axis=1)):
        # The white chest is in front of the far arm. Follow its painted
        # contour independently on every scanline of the wrist area.
        chest = pixels[y, 175:218, :]
        bright = (chest[:, :3].min(axis=1) > 160) & (chest[:, 3] > 200)
        edge = 175 + np.flatnonzero(bright)[-1] + 2
        alpha[y, :edge] = 0
        alpha[y, edge] //= 2
    overlay.putalpha(Image.fromarray(alpha))


def render_atlas():
    pair = Image.open(RESOURCES / "Art/outfit_gloves.png").convert("RGBA")
    artwork = []
    for bounds, width, far in MITTENS:
        mitten = pair.crop(bounds).transpose(Image.Transpose.ROTATE_180)
        size = width * 4, round(width * 4 * mitten.height / mitten.width)
        artwork.append((mitten.resize(size, Image.Resampling.LANCZOS), far))

    atlas = Image.new("RGBA", (TILE * 6, TILE * 6))
    for index in range(36):
        source = ANIMATIONS / "Walk" / f"walk_{index + 1:02}.png"
        with Image.open(source) as frame:
            pixels = np.asarray(frame.convert("RGBA"))
        tile = Image.new("RGBA", (TILE, TILE))
        for original, far in artwork:
            x, y, angle = hand_pose(pixels, far)
            # The silhouette of the near mitten is asymmetrical. Align the
            # palm rather than the thumb with the axis of the forearm.
            x += -1 if far else 2
            mitten = original.rotate(angle, Image.Resampling.BICUBIC, expand=True)
            mitten = mitten.resize((round(mitten.width / 4), round(mitten.height / 4)),
                                   Image.Resampling.LANCZOS)
            layer = Image.new("RGBA", (TILE, TILE))
            layer.alpha_composite(mitten, (round(x - mitten.width / 2),
                                           round(y - mitten.height / 2)))
            if far:
                behind_torso(layer, pixels)
            tile.alpha_composite(layer)
        atlas.alpha_composite(tile, (index % 6 * TILE, index // 6 * TILE))

    destination = ANIMATIONS / "WearWalk" / "outfit_gloves.png"
    destination.parent.mkdir(exist_ok=True)
    atlas.save(destination, optimize=True)


if __name__ == "__main__":
    render_atlas()
