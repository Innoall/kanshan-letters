"""Fit the Swiss sweater artwork to each source walk pose. Requires Pillow, NumPy and OpenCV."""

from pathlib import Path

import cv2
import numpy as np
from PIL import Image


RESOURCES = Path(__file__).resolve().parents[1] / "KanshanApp/Resources"
FRAME_SIZE = 320

# Coordinates in the 324 × 600 normalized full-body Figma illustration.
# Trace along each sleeve's inside seam to separate it from the knit body.
LEFT_SLEEVE = [(47,249), (63,257), (74,274), (73,293), (65,315),
               (58,346), (54,374), (48,398), (3,397), (0,367),
               (0,333), (22,285)]
RIGHT_SLEEVE = [(264,248), (278,258), (298,291), (324,340), (324,399),
                (282,401), (274,374), (268,345), (262,310), (251,278)]


def polygon(points, size):
    mask = np.zeros(size, dtype=np.uint8)
    cv2.fillPoly(mask, [np.int32(points)], 255, lineType=cv2.LINE_AA)
    return mask


def sweater_parts():
    source = Image.open(RESOURCES / "Art/character_sweater.png").convert("RGBA")
    source = np.array(source.crop((8, 11, 904, 1672)).resize((324, 600), Image.Resampling.LANCZOS))
    # The opaque sweater contains cream wool. Fill its connected silhouette,
    # including the mountain pattern, then intersect with the traced cutouts.
    red, _, blue, alpha = source.transpose(2, 0, 1).astype(int)
    y = np.indices(red.shape)[0]
    wool = np.uint8((red - blue > 5) & (alpha > 35) & (y >= 210) & (y < 492)) * 255
    wool = cv2.morphologyEx(wool, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    contours, _ = cv2.findContours(wool, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    garment = cv2.drawContours(np.zeros_like(wool), [max(contours, key=cv2.contourArea)], 0, 255, -1)
    # Black paws and gray body border are outside the material.
    garment = np.minimum(garment, source[:, :, 3])
    torso_edge = [(45,203),(271,203),(274,254),(270,292),(266,335),(276,386),
                  (278,425),(272,447),(267,477),(254,494),(62,494),(40,474),
                  (37,444),(33,417),(40,390),(54,362),(60,328),(66,304),
                  (50,292),(42,266)]
    regions = [torso_edge, LEFT_SLEEVE, RIGHT_SLEEVE]
    parts = []
    for region in regions:
        part = source.copy()
        mask = np.minimum(garment, polygon(region, garment.shape))
        part[:, :, 3] = mask
        parts.append(part)
    # The sleeve in the standing drawing hides the side seam. Extend the
    # existing knit pattern sideways before placing the moving near sleeve.
    torso = parts[0]
    sections = np.float32([
        # y, unobstructed source span, new outer side seams
        (249, 49, 266, 49, 266), (270, 48, 268, 46, 269),
        (293, 67, 261, 44, 270), (318, 69, 257, 42, 272),
        (344, 63, 262, 41, 274), (372, 58, 267, 39, 275),
        (397, 54, 272, 37, 276), (426, 40, 273, 37, 276),
        (444, 41, 268, 41, 268),
    ])
    for row in range(249, 445):
        left, right, outer_left, outer_right = [
            round(np.interp(row, sections[:, 0], sections[:, col])) for col in range(1, 5)
        ]
        strip = source[row:row+1, left:right+1]
        extended = cv2.resize(strip, (outer_right-outer_left+1, 1), interpolation=cv2.INTER_LINEAR)[0]
        # Standing art already has a drawn side edge below the sleeve.
        darken = min(1.0, (row-249)/12, (444-row)/12)
        extended[[0,-1], :3] = np.uint8(extended[[0,-1], :3]*(1-.5*darken))
        torso[row, :, 3] = 0
        torso[row, outer_left:outer_right+1] = extended
    return parts


def arm_track(frame, near):
    """Locate the dark arm on this row, excluding body and tail outlines."""
    pixels = np.asarray(frame)
    dark = (pixels[:, :, 0] < 133) & (pixels[:, :, 3] > 128)
    x_min, x_max = (43, 160) if near else (200, 269)
    centers = []
    silhouette = np.zeros_like(dark)
    for y in range(137, 237):
        xs = np.flatnonzero(dark[y, x_min:x_max]) + x_min
        groups = np.split(xs, np.flatnonzero(np.diff(xs) > 1) + 1)
        run = max(groups, key=len)
        if len(run) >= 8:
            centers.append((y, (run[0] + run[-1]) / 2, len(run)))
            silhouette[y, run[0]:run[-1]+1] = True
    profile = np.array(centers)
    bottom = int(profile[-1, 0])
    cuff_y = bottom - 19
    cuff_x = np.interp(cuff_y, profile[:, 0], profile[:, 1])
    shoulder_x = np.interp(149, profile[:, 0], profile[:, 1])
    width = np.median(profile[(profile[:, 0] >= cuff_y-4) & (profile[:, 0] <= cuff_y+3), 2])
    return ((shoulder_x, 146), (cuff_x, cuff_y), width, bottom, silhouette)


def transform(part, matrix):
    # Premultiplied interpolation keeps transparent neighboring pixels from
    # bleeding underlying dark paw or white fur colors into the fabric edge.
    pixels = part.astype(np.float32) / 255
    pixels[:, :, :3] *= pixels[:, :, 3, None]
    warped = cv2.warpAffine(pixels, matrix, (FRAME_SIZE, FRAME_SIZE), flags=cv2.INTER_LINEAR)
    warped[:, :, :3] /= np.maximum(warped[:, :, 3, None], 1e-5)
    return Image.fromarray(np.uint8(np.clip(warped * 255 + .5, 0, 255)))


def place_sleeve(part, track, near):
    source_shoulder, source_cuff = ((50, 251), (28, 389)) if near else ((264,251), (302,390))
    shoulder, cuff, width, _, _ = track
    shoulder = np.array(shoulder)
    cuff = np.array(cuff)
    source_side = np.array([source_cuff[1]-source_shoulder[1], source_shoulder[0]-source_cuff[0]])
    target_side = np.array([cuff[1]-shoulder[1], shoulder[0]-cuff[0]])
    source_width = 45
    desired_width = width + 4
    source_edge = source_cuff + source_side / np.linalg.norm(source_side) * source_width
    target_edge = cuff + target_side / np.linalg.norm(target_side) * desired_width
    matrix = cv2.getAffineTransform(np.float32([source_shoulder, source_cuff, source_edge]),
                                    np.float32([shoulder, cuff, target_edge]))
    return transform(part, matrix)


def make_frame(parts, frame):
    near = arm_track(frame, True)
    far = arm_track(frame, False)
    # The nose and neck translate together through the walk cycle.
    pixels = np.asarray(frame)
    nose = (pixels[67:127, 152:213, 0] < 108) & (pixels[67:127, 152:213, 3] > 160)
    ys, xs = np.nonzero(nose)
    dx, dy = np.mean(xs)+152-184, np.mean(ys)+67-97
    body = transform(parts[0], np.float32([[.50,0,70+dx],[0,.50,20+dy]]))
    # Preserve the forward paw where it passes across the jumper below the cuff.
    y = np.indices((FRAME_SIZE, FRAME_SIZE))[0]
    paw = near[4] & (y > near[1][1]-3)
    body_alpha = np.array(body.getchannel("A"))
    body_alpha[paw] = 0
    body.putalpha(Image.fromarray(body_alpha))
    overlay = place_sleeve(parts[2], far, False)
    overlay.alpha_composite(body)
    overlay.alpha_composite(place_sleeve(parts[1], near, True))
    return overlay


def main():
    parts = sweater_parts()
    sheet = Image.new("RGBA", (6 * FRAME_SIZE, 6 * FRAME_SIZE))
    for index in range(36):
        frame = Image.open(RESOURCES / f"Animations/Walk/walk_{index+1:02}.png").convert("RGBA")
        overlay = make_frame(parts, frame)
        sheet.paste(overlay, (FRAME_SIZE*(index%6), FRAME_SIZE*(index//6)))
    target = RESOURCES / "Animations/WearWalk/outfit_sweater.png"
    target.parent.mkdir(exist_ok=True)
    sheet.save(target, optimize=True)


if __name__ == "__main__":
    main()
