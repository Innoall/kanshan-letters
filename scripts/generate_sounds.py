#!/usr/bin/env python3
"""Generate quiet fallback PCM cues without overwriting user-imported tracks.

Run: python3 scripts/generate_sounds.py
No downloads or third-party audio libraries are used by this fallback generator.
Imported assets are rebuilt separately with scripts/prepare_imported_audio.py.
"""
from __future__ import annotations

from array import array
import hashlib
import json
import math
from pathlib import Path
import random
import sys
import wave

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "KanshanApp/Resources/Sounds"
SAMPLE_RATE = 22_050
TAU = 2.0 * math.pi


def silence(duration: float) -> list[float]:
    return [0.0] * round(duration * SAMPLE_RATE)


def add_note(samples: list[float], start: float, duration: float,
             frequency: float, gain: float) -> None:
    """A rounded sine tone with a quiet second partial and smooth ends."""
    first = round(start * SAMPLE_RATE)
    count = round(duration * SAMPLE_RATE)
    for step in range(count):
        index = first + step
        if index >= len(samples):
            break
        position = step / max(1, count - 1)
        envelope = math.sin(math.pi * position) ** 2 * math.exp(-1.7 * position)
        phase = TAU * frequency * step / SAMPLE_RATE
        tone = (math.sin(phase) + 0.12 * math.sin(2 * phase)) / 1.12
        samples[index] += gain * envelope * tone


def add_rustle(samples: list[float], start: float, duration: float,
               gain: float, seed: int) -> None:
    """Low-pass noise, deliberately soft rather than a sharp paper crack."""
    generator = random.Random(seed)
    first = round(start * SAMPLE_RATE)
    count = round(duration * SAMPLE_RATE)
    filtered = 0.0
    for step in range(count):
        index = first + step
        if index >= len(samples):
            break
        filtered += 0.075 * (generator.uniform(-1.0, 1.0) - filtered)
        envelope = math.sin(math.pi * step / max(1, count - 1)) ** 2
        samples[index] += gain * envelope * filtered


def interaction_cues() -> dict[str, list[float]]:
    pet = silence(0.38)
    add_note(pet, 0.01, 0.24, 440.00, 0.095)
    add_note(pet, 0.13, 0.24, 392.00, 0.075)

    feed = silence(0.46)
    add_note(feed, 0.01, 0.22, 293.66, 0.09)
    add_note(feed, 0.19, 0.25, 349.23, 0.085)

    letter = silence(0.66)
    add_rustle(letter, 0.01, 0.30, 0.035, 419)
    add_note(letter, 0.14, 0.32, 349.23, 0.075)
    add_note(letter, 0.31, 0.33, 440.00, 0.065)

    checkin = silence(0.74)
    add_note(checkin, 0.01, 0.32, 349.23, 0.075)
    add_note(checkin, 0.20, 0.34, 440.00, 0.070)
    add_note(checkin, 0.40, 0.32, 523.25, 0.065)
    return {"pet": pet, "feed": feed, "letter": letter, "checkin": checkin}


def ambient_loop() -> list[float]:
    """An eight-second, very faint indoor/fireplace-like noise bed."""
    samples = silence(8.0)
    generator = random.Random(20261118)
    low = slow = 0.0
    for index in range(len(samples)):
        low += 0.045 * (generator.uniform(-1.0, 1.0) - low)
        slow += 0.009 * (low - slow)
        # Several broad, slow movements suggest indoor air and a distant fire.
        time = index / SAMPLE_RATE
        movement = 0.72 + 0.15 * math.sin(TAU * time / 8.0) + 0.10 * math.sin(TAU * time / 2.0)
        samples[index] = (0.055 * low + 0.025 * slow) * movement
    for index in range(9):
        start = generator.uniform(0.45, 7.30)
        add_rustle(samples, start, generator.uniform(0.10, 0.23), 0.018, index + 71)
    # Both ends reach exact silence; repeating the file introduces no boundary click.
    fade = round(0.35 * SAMPLE_RATE)
    for step in range(fade):
        gain = math.sin(math.pi * 0.5 * step / (fade - 1)) ** 2
        samples[step] *= gain
        samples[-1 - step] *= gain
    return samples


def write_sound(name: str, samples: list[float]) -> dict:
    # Retain intentional quiet levels. No full-scale normalization is applied.
    peak = max(abs(sample) for sample in samples)
    if peak > 0.14:
        raise ValueError(f"Unexpectedly loud generated cue: {name}, peak={peak}")
    pcm = array("h", (round(max(-1.0, min(1.0, sample)) * 32767) for sample in samples))
    if sys.byteorder != "little":
        pcm.byteswap()
    path = OUTPUT / f"{name}.wav"
    with wave.open(str(path), "wb") as audio:
        audio.setnchannels(1)
        audio.setsampwidth(2)
        audio.setframerate(SAMPLE_RATE)
        audio.writeframes(pcm.tobytes())
    rms = math.sqrt(sum(sample * sample for sample in samples) / len(samples))
    return {
        "file": path.name,
        "duration_seconds": len(samples) / SAMPLE_RATE,
        "sample_rate": SAMPLE_RATE,
        "channels": 1,
        "sample_width_bits": 16,
        "peak_dbfs": round(20 * math.log10(max(peak, 1e-12)), 2),
        "rms_dbfs": round(20 * math.log10(max(rms, 1e-12)), 2),
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    samples = interaction_cues()
    samples["ambient"] = ambient_loop()
    imported_path = OUTPUT / "imported-audio-manifest.json"
    imported = json.loads(imported_path.read_text()).get("sounds", {}) if imported_path.exists() else {}
    records = {}
    for name, values in samples.items():
        if name in imported:
            path = OUTPUT / imported[name]["file"]
            if not path.exists():
                raise FileNotFoundError(f"Imported sound is missing; run prepare_imported_audio.py: {path}")
            records[name] = imported[name]
        else:
            records[name] = write_sound(name, values)
    records.update(imported)
    manifest = {
        "version": 2 if imported else 1,
        "source": "User-selected Pixabay imports plus original generated pet/feed cues." if imported else "Original deterministic synthesis by scripts/generate_sounds.py; no external audio.",
        "encoding": "Per-record; imported PCM 44100Hz or AAC; generated pet/feed PCM 22050Hz." if imported else "RIFF WAVE, signed little-endian PCM, mono, 22050 Hz, 16 bit",
        "ambient_loop_seconds": imported.get("ambient", {}).get("duration_seconds", 8),
        "sounds": records,
    }
    (OUTPUT / "sound-manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps(records, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
