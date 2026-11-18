#!/usr/bin/env python3
"""Build named iOS art, asset catalogs, and frame animations from local originals.

Run with a Python installation containing Pillow, for example the bundled Codex
Python. All inputs remain untouched. Re-running replaces only generated files.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import shutil
from zipfile import ZipFile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "resources/figma-reference/assets"
RESOURCES = ROOT / "KanshanApp/Resources"
ART = RESOURCES / "Art"
CATALOG = RESOURCES / "Assets.xcassets"
ANIMATIONS = RESOURCES / "Animations"

# Reviewed against the original 60-image contact sheet and full-resolution art.
# The short Figma image hash identifies the source independently of index order.
SPECS = [
    ("photo_dali", "65d00b6f", "Lakeside travel photograph used for Dali."),
    ("photo_mohe", "b862e86a", "Aurora travel photograph used for Mohe."),
    ("photo_temple_island", "2868eb7e", "Temple on an island; no unsupported destination attribution."),
    ("cushion", "544d66d6", "Separate blue floor cushion."),
    ("room_base", "6693d2e2", "Empty full-height ice room, no furniture or character."),
    ("fireplace", "eba89ce0", "Separate stove with chimney."),
    ("outfit_hat", "bd624f75", "Blue knit hat, static transparent accessory."),
    ("outfit_goggles", "e469a028", "Yellow snow goggles, static transparent accessory."),
    ("food_fish", "17782226", "Two dried fish."),
    ("door", "92b70868", "Separate blue arched door."),
    ("outfit_gloves", "9e06c6a7", "Blue mittens, static transparent accessory."),
    ("food_pie", "835164b6", "Pie slice."),
    ("lamp", "908991de", "Pendant lamp including suspension wire."),
    ("carpet", "d97fe5f6", "Blue oval carpet."),
    ("room_light_halo", "f9d15eed", "Soft transparent horizontal warm light halo."),
    ("character_standing_small", "c5b75e98", "Small bare character source."),
    ("food_nuts", "7fe381f1", "Nuts in shells."),
    ("bookshelf", "1fee7f68", "Wall shelf with books and storage box."),
    ("room_light_glow", "a29d6fd6", "Soft transparent vertical warm light glow."),
    ("display_shelf", "cda018af", "Wall shelf with mountain ornaments."),
    ("photo_kamakura", "79c65e3e", "Seaside travel photograph used for Kamakura."),
    ("character_standing_tall", "491577cd", "Tall bare character source."),
    ("ladder", "c6570084", "Separate ladder."),
    ("desk", "5c3a92e0", "Desk with map, stool, and backpack."),
    ("boots", "7154e655", "Boots and doormat."),
    ("food_bowl", "5b554e06", "Bowl on a low stool."),
    ("window_day", "b3a69fd6", "Light snowy round window."),
    ("bench", "d771b4ca", "Low wooden bench with folded blanket."),
    ("character_standing_compact", "418cf8d5", "Tightly cropped 153x280 bare character."),
    ("calendar", "4b3feed0", "Wall calendar and paper notes."),
    ("room_night_overlay", "448e19f8", "Full-height translucent blue snow/night overlay."),
    ("character_sweater", "45134fc7", "Static character wearing the knit sweater."),
    ("window_night", "0a428629", "Dark snowy round window."),
    ("character_goggles", "68d09dcb", "Static character wearing snow goggles."),
    ("character_hat", "e08dbe24", "Static character wearing blue knit hat."),
    ("outfit_star", "86b4b41c", "Yellow star hair clip, static accessory."),
    ("character_scarf", "67282738", "Static character wearing red scarf."),
    ("outfit_bandana", "5b71174b", "Blue tie-dye bandana, static accessory."),
    ("outfit_scarf_red", "84fed552", "Red scarf, static transparent accessory."),
    ("outfit_sweater", "f5e4f67b", "Cream patterned sweater, static accessory."),
    ("food_bento", "ee6ab52e", "Bento lunch box."),
    ("character_bandana", "02d21850", "Static character wearing blue bandana."),
    ("outfit_bell", "5ecafd74", "Bell with blue ribbon, static accessory."),
    ("table", "5b12045a", "Low round table with cookies."),
    ("outfit_scarf_blue", "052cfcd6", "Blue striped scarf, static accessory."),
    ("wardrobe", "a8c67b55", "Separate blue wardrobe with hanging scarf."),
    ("room_background_thumbnail", "97205723", "Small furnished room preview, no character."),
    ("bed", "bee7f234", "Bed, platform, and supporting posts."),
    ("food_rice", "fc101975", "Rice ball."),
    ("app_icon_small", "aa27f6a9", "Small transparent rounded stamp icon."),
    ("character_bell", "cb0eff64", "Static character wearing bell."),
    ("food_cocoa", "5de4d526", "Mug of cocoa."),
    ("nightstand", "22552128", "Small wooden nightstand with books."),
    ("room_warm_glow", "64a5a73d", "Soft warm vertical glow."),
    ("room_landscape_preview", "c7229370", "Landscape room presentation with blank left area."),
    ("character_standing", "6a8034e8", "High-resolution bare standing character."),
    ("letter_paper", "060bc3ec", "Transparent hand-painted pale blue letter paper."),
    ("app_icon", "51df2299", "High-resolution opaque stamp icon source."),
    ("room_background", "01db7937", "Furnished room background; includes furniture, no character."),
    ("room_presentation", "e04a0fd0", "Large landscape room presentation with blank left area."),
]

ALIASES = {"character_scarf_red": "character_scarf"}


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def image_metadata(path: Path) -> dict:
    with Image.open(path) as image:
        width, height = image.size
        if "A" in image.getbands():
            alpha = image.getchannel("A")
            extrema = alpha.getextrema()
            bbox = alpha.getbbox()
            solid_bbox = alpha.point(lambda value: 255 if value >= 128 else 0).getbbox()
        else:
            extrema = (255, 255)
            bbox = solid_bbox = (0, 0, width, height)
        return {
            "width": width,
            "height": height,
            "mode": image.mode,
            "has_alpha_channel": "A" in image.getbands(),
            "has_transparency": extrema[0] < 255,
            "alpha_range": list(extrema),
            "alpha_bbox": list(bbox) if bbox else None,
            "alpha_bbox_at_128": list(solid_bbox) if solid_bbox else None,
        }


def write_imageset(name: str, source: Path) -> str:
    imageset = CATALOG / f"{name}.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    filename = name + source.suffix.lower()
    shutil.copyfile(source, imageset / filename)
    write_json(imageset / "Contents.json", {
        "images": [{"filename": filename, "idiom": "universal", "scale": "1x"}],
        "info": {"author": "xcode", "version": 1},
        "properties": {"preserves-vector-representation": False},
    })
    return str((imageset / filename).relative_to(ROOT))


def build_art() -> dict:
    index = json.loads((SOURCE / "index.json").read_text())
    records = index["assets"]
    if len(SPECS) != 60 or len(records) != 60:
        raise ValueError("Expected the reviewed 60-image Figma source inventory")
    ART.mkdir(parents=True, exist_ok=True)
    CATALOG.mkdir(parents=True, exist_ok=True)
    write_json(CATALOG / "Contents.json", {"info": {"author": "xcode", "version": 1}})
    assets = {}
    used_sources = set()
    for name, prefix, note in SPECS:
        candidates = [record for record in records if record["output_file"].startswith(prefix)]
        if len(candidates) != 1:
            raise ValueError(f"Ambiguous or missing source for {name}: {prefix}")
        record = candidates[0]
        source = SOURCE / record["output_file"]
        raw = source.read_bytes()
        if digest(raw) != record["sha256"]:
            raise ValueError(f"Source checksum mismatch: {source}")
        output = ART / (name + source.suffix.lower())
        shutil.copyfile(source, output)
        assets[name] = {
            "source": str(source.relative_to(ROOT)),
            "source_internal_path": record["original_internal_path"],
            "file": str(output.relative_to(ROOT)),
            "catalog_file": write_imageset(name, source),
            "bytes": len(raw),
            "sha256": digest(raw),
            "note": note,
            **image_metadata(source),
        }
        used_sources.add(source.name)
    if len(used_sources) != len(records):
        raise ValueError("Source images were duplicated or omitted from mapping")
    for alias, original in ALIASES.items():
        entry = assets[original]
        source = ROOT / entry["file"]
        output = ART / (alias + source.suffix.lower())
        shutil.copyfile(source, output)
        assets[alias] = {
            **entry,
            "alias_of": original,
            "file": str(output.relative_to(ROOT)),
            "catalog_file": write_imageset(alias, source),
        }
    manifest = {
        "version": 1,
        "source_inventory": "resources/figma-reference/assets/index.json",
        "bbox_convention": "[left, top, right-exclusive, bottom-exclusive], original image pixels",
        "source_image_count": 60,
        "named_image_count": len(assets),
        "room_background_contains_character": False,
        "room_background_contains_furniture": True,
        "room_base_contains_character": False,
        "room_base_contains_furniture": False,
        "missing_destination_art": ["photo_swiss"],
        "outfits_are_static": True,
        "assets": assets,
    }
    write_json(ART / "mapping.json", manifest)
    return manifest


def build_app_icon(art: dict) -> dict:
    source = ROOT / art["assets"]["app_icon"]["file"]
    with Image.open(source) as image:
        stamp = image.convert("RGB")
        stamp.thumbnail((920, 920), Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", (1024, 1024), (241, 247, 248))
        canvas.paste(stamp, ((1024 - stamp.width) // 2, (1024 - stamp.height) // 2))
    appicon = CATALOG / "AppIcon.appiconset"
    appicon.mkdir(parents=True, exist_ok=True)
    output = appicon / "AppIcon-1024.png"
    canvas.save(output, format="PNG", optimize=True)
    write_json(appicon / "Contents.json", {
        "images": [{
            "filename": output.name,
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        }],
        "info": {"author": "xcode", "version": 1},
    })
    return {"file": str(output.relative_to(ROOT)), "width": 1024, "height": 1024, "mode": "RGB", "has_transparency": False}


def build_animations() -> dict:
    jobs = [
        ("walk", "Walk", "刘看山_36帧无骨骼走路补帧版.zip", "walk", 36),
        ("pet", "Pet", "刘看山_摸摸反应_32帧无骨骼素材包.zip", "pet", 32),
    ]
    result = {"version": 1, "animations": {}}
    for animation_id, folder_name, archive_name, prefix, count in jobs:
        target = ANIMATIONS / folder_name
        target.mkdir(parents=True, exist_ok=True)
        archive = ROOT / archive_name
        with ZipFile(archive) as zipped:
            parameter_bytes = zipped.read("04_动画参数.json")
            parameters = json.loads(parameter_bytes)
            if parameters["frameCount"] != count or len(parameters["frames"]) != count:
                raise ValueError(f"Frame count mismatch: {archive_name}")
            manifest_frames = []
            for number, frame in enumerate(parameters["frames"], 1):
                expected = f"透明帧/{prefix}_{number:02}.png"
                if frame["file"] != expected:
                    raise ValueError(f"Frame order mismatch: {archive_name}")
                raw = zipped.read(expected)
                output = target / f"{prefix}_{number:02}.png"
                output.write_bytes(raw)
                metadata = image_metadata(output)
                if metadata["width"] != 320 or metadata["height"] != 320 or not metadata["has_transparency"]:
                    raise ValueError(f"Invalid animation frame: {expected}")
                manifest_frames.append({
                    "file": str(output.relative_to(RESOURCES)),
                    "durationMs": frame["durationMs"],
                    "sha256": digest(raw),
                })
            # The original parameter JSON is retained byte-for-byte alongside PNGs.
            (target / "animation-manifest.json").write_bytes(parameter_bytes)
            (target / "使用说明.txt").write_bytes(zipped.read("06_使用说明.txt"))
        result["animations"][animation_id] = {
            "folder": f"Animations/{folder_name}",
            "frameCount": count,
            "canvas": parameters["canvas"],
            "pivot": parameters["pivot"],
            "cycleDurationMs": parameters["cycleDurationMs"],
            "loop": parameters["loop"],
            "frames": manifest_frames,
            "originalParameters": f"Animations/{folder_name}/animation-manifest.json",
        }
    write_json(ANIMATIONS / "animation-manifest.json", result)
    return result


def main() -> None:
    art = build_art()
    icon = build_app_icon(art)
    animations = build_animations()
    art["app_icon_derived"] = icon
    write_json(ART / "mapping.json", art)
    print(json.dumps({
        "named_art_assets": art["named_image_count"],
        "animation_frames": {key: value["frameCount"] for key, value in animations["animations"].items()},
        "mapping": str((ART / "mapping.json").relative_to(ROOT)),
        "app_icon": icon,
    }, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
