"""Test one note photo with the trained model.

Example: python test_currency.py /path/to/note.jpg
"""

from __future__ import annotations

import sys
from pathlib import Path

BASE = Path(__file__).resolve().parent
MODEL = BASE.parent / "backend" / "currency_model.pt"


def main() -> int:
    if len(sys.argv) != 2:
        print("Use: python test_currency.py /path/to/note.jpg")
        return 1
    photo = Path(sys.argv[1]).expanduser()
    if not MODEL.exists():
        print("Stop: backend/currency_model.pt does not exist yet.")
        return 1
    if not photo.exists():
        print("Stop: photo not found:", photo)
        return 1

    from ultralytics import YOLO

    result = YOLO(str(MODEL)).predict(str(photo), verbose=False)[0]
    if result.probs is None:
        print("Stop: this file is not a classification model.")
        return 1
    value = result.names[int(result.probs.top1)]
    confidence = float(result.probs.top1conf)
    print(f"Prediction: Rs {value}")
    print(f"Confidence: {confidence:.3f}")
    if confidence < 0.70:
        print("The app will not speak this value because confidence is low.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
