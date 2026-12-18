"""Check note photos and split them into train and validation folders."""

from __future__ import annotations

import random
import shutil
import sys
from pathlib import Path

BASE = Path(__file__).resolve().parent
RAW = BASE / "raw"
DATASET = BASE / "dataset"
CLASSES = ["10", "20", "50", "100", "500", "1000", "5000"]
EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
MINIMUM = 10


def photos_for(note: str) -> list[Path]:
    folder = RAW / note
    if not folder.exists():
        return []
    return sorted(
        path for path in folder.iterdir()
        if path.is_file() and path.suffix.lower() in EXTENSIONS
    )


def main() -> int:
    photos = {note: photos_for(note) for note in CLASSES}
    print("Photo count:")
    for note, items in photos.items():
        print(f"  Rs {note}: {len(items)}")

    missing = [note for note, items in photos.items() if len(items) < MINIMUM]
    if missing:
        print()
        print(f"Stop: every note needs at least {MINIMUM} photos.")
        print("Missing or low notes:", ", ".join(missing))
        print("For a good demo, use 30 or more photos for every note.")
        return 1

    if DATASET.exists():
        shutil.rmtree(DATASET)

    rng = random.Random(42)
    for note, items in photos.items():
        items = items[:]
        rng.shuffle(items)
        validation_count = max(2, round(len(items) * 0.20))
        splits = {
            "val": items[:validation_count],
            "train": items[validation_count:],
        }
        for split, split_photos in splits.items():
            target = DATASET / split / note
            target.mkdir(parents=True, exist_ok=True)
            for index, photo in enumerate(split_photos, start=1):
                shutil.copy2(photo, target / f"{note}_{index:04d}{photo.suffix.lower()}")

    print()
    print("Dataset ready:", DATASET)
    print("Next run: python train_currency.py")
    return 0


if __name__ == "__main__":
    sys.exit(main())
