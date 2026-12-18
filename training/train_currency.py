"""Train the Pakistani currency classifier and copy it to the backend."""

from __future__ import annotations

import shutil
import sys
from pathlib import Path

BASE = Path(__file__).resolve().parent
DATASET = BASE / "dataset"
BACKEND_MODEL = BASE.parent / "backend" / "currency_model.pt"
CLASSES = ["10", "20", "50", "100", "500", "1000", "5000"]


def main() -> int:
    missing = [
        f"{split}/{note}"
        for split in ("train", "val")
        for note in CLASSES
        if not any((DATASET / split / note).glob("*"))
    ]
    if missing:
        print("Stop: dataset is not ready.")
        print("Missing folders:", ", ".join(missing))
        print("First add photos in training/raw, then run prepare_dataset.py")
        return 1

    try:
        from ultralytics import YOLO
    except ImportError:
        print("Stop: ultralytics is not installed in this Python environment.")
        return 1

    model = YOLO("yolo11n-cls.pt")
    results = model.train(
        data=str(DATASET),
        epochs=80,
        imgsz=224,
        batch=16,
        patience=20,
        project=str(BASE / "runs"),
        name="currency",
        exist_ok=True,
    )
    best = Path(results.save_dir) / "weights" / "best.pt"
    if not best.exists():
        print("Stop: training finished but best.pt was not found:", best)
        return 1

    BACKEND_MODEL.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(best, BACKEND_MODEL)
    print()
    print("Training done.")
    print("Model copied to:", BACKEND_MODEL)
    print("Restart the backend, then test every note in the app.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
