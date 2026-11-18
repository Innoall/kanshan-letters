"""Build walk-only accessory overlays from the wardrobe portraits and supplied poses.

Requires Pillow, NumPy and OpenCV. Tiles stay in the original 320 px coordinate
system. Each atlas contains the accessory and its ink outline.
"""
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

RESOURCES = Path(__file__).resolve().parents[1] / 'KanshanApp/Resources'
ART = RESOURCES / 'Art'
ANIMATIONS = RESOURCES / 'Animations'
TILE = 320
# Colors unique to each piece are picked at double resolution, then grown just
# enough to preserve its original hand-drawn ink. Bounds exclude face markings.
# The second coordinate is the eye of the character wearing that piece.
PIECES = {
    'scarf_red': ('scarf', (93,108,222,222), (145,83), 1.0),
    'scarf_blue': ('scarf', (93,108,222,222), (145,83), 1.0),
    'bandana': ('bandana', (94,115,231,201), (147,83), 1.04),
    'bell': ('bell', (98,119,214,177), (146,83), 1.07),
    'hat': ('hat', (108,20,218,105), (147,103), 1.08),
    'goggles': ('goggles', (103,40,207,80), (145,88), 1.1),
}


def normalized_portrait(name):
    im = Image.open(ART / f'character_{name}.png').convert('RGBA')
    im = im.crop(im.getchannel('A').point(lambda a: 255 if a > 100 else 0).getbbox())
    return place_portrait(im)


def place_portrait(im):
    height = 560
    width = round(im.width * height / im.height)
    canvas = Image.new('RGBA', (640, 640))
    canvas.paste(im.resize((width, height), Image.Resampling.LANCZOS), (round(315 - width / 2), 48))
    return canvas


def extract_piece(key, portrait, bounds):
    pixels = np.asarray(portrait)
    r,g,b,a = np.moveaxis(pixels.astype('int16'), 2, 0)
    x0,y0,x1,y1 = (2*n for n in bounds)
    colored = ((b-r > 17) | (r-b > 17)) & (a > 64)
    if key.startswith('scarf_'):
        colored = (r-b > 17) & (a > 64)
    selected = np.zeros(a.shape, dtype='uint8')
    selected[y0:y1,x0:x1] = colored[y0:y1,x0:x1].astype('uint8')*255
    # Keep internal off-white stitching, flourishes and borders. Small color
    # specks round the artwork are discarded by contour area.
    selected = cv2.morphologyEx(selected, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))
    contours,_ = cv2.findContours(selected, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    fill = np.zeros_like(selected)
    cv2.drawContours(fill,[c for c in contours if cv2.contourArea(c)>18],-1,255,cv2.FILLED)
    edge = cv2.dilate(fill,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(9,9)))
    # Stop dilation where the outer garment line meets the light body.
    edge[(r>158) & (abs(b-r)<18)] = 0
    mask = cv2.GaussianBlur(np.maximum(fill,edge),(3,3),0.6)
    if key == 'scarf_blue':
        catalog_name='character_wearing_blue_scarf'
        portrait = place_portrait(Image.open(RESOURCES/f'Assets.xcassets/{catalog_name}.imageset/{catalog_name}.png'))
    piece = portrait.copy()
    piece.putalpha(Image.fromarray(np.minimum(mask,np.asarray(piece)[:,:,3])))
    return piece.resize((TILE,TILE), Image.Resampling.LANCZOS)


def eye_and_front_arm(frame):
    rgba = np.asarray(frame)
    darkness = np.max(rgba[:,:,:3],axis=2)
    y,x = np.indices(darkness.shape)
    eye = (x>127)&(x<151)&(y>76)&(y<103)&(darkness<125)&(rgba[:,:,3]>100)
    arm_region = (x<173)&(y>=140)&(y<241)&(rgba[:,:,3]>40)
    # Only the near arm paints in front of the scarf tails. Restrict the mask
    # to the dark filled limb, avoiding the thin outlines of the torso/tail.
    arm = ((darkness<156)&arm_region).astype('uint8')*255
    arm = cv2.morphologyEx(arm,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))
    arm = cv2.GaussianBlur(cv2.dilate(arm,np.ones((3,3),dtype='uint8')),(3,3),0.6)
    return (x[eye].mean(),y[eye].mean()),arm


def main():
    frames = [Image.open(p).convert('RGBA') for p in sorted((ANIMATIONS/'Walk').glob('walk_*.png'))]
    if len(frames) != 36:
        raise ValueError('Expected the original 36 walking poses')
    anchors = [eye_and_front_arm(f) for f in frames]
    out = ANIMATIONS/'WearWalk'
    out.mkdir(exist_ok=True)
    pieces = {k:(extract_piece(k,normalized_portrait(name),bounds),eye,scale)
              for k,(name,bounds,eye,scale) in PIECES.items()}
    star = Image.open(ART/'outfit_star.png').convert('RGBA')
    star = star.crop((105,385,1148,919)).resize((53,27),Image.Resampling.LANCZOS)
    layer = Image.new('RGBA', (TILE, TILE))
    layer.paste(star, (170, 35))
    pieces['star']=(layer,(145,83),1)
    for name, (piece, source_eye, scale) in pieces.items():
        atlas = Image.new('RGBA', (6 * TILE, 6 * TILE))
        for index, (eye, arm) in enumerate(anchors):
            offset_x = source_eye[0] - eye[0] / scale
            offset_y = source_eye[1] - eye[1] / scale
            inverse_transform = (1 / scale, 0, offset_x, 0, 1 / scale, offset_y)
            overlay = piece.transform(
                (TILE, TILE), Image.Transform.AFFINE, inverse_transform, Image.Resampling.BICUBIC
            )
            if name.startswith('scarf_') or name in ('bell', 'bandana'):
                alpha = np.asarray(overlay.getchannel('A')).astype('uint16')
                visible = (alpha * (255 - arm) // 255).astype('uint8')
                overlay.putalpha(Image.fromarray(visible))
            atlas.paste(overlay, (index % 6 * TILE, index // 6 * TILE))
        atlas.save(out / f'outfit_{name}.png')


if __name__ == '__main__':
    main()
