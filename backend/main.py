"""Roshnai FastAPI backend.

Text reading runs on the phone, so this backend has no EasyOCR.
The AI library is loaded only when a feature is first used. This lets
the health and honest currency checks run even before the large model
libraries finish installing. No result is invented when a model is absent.
"""

from __future__ import annotations

import io
import os
from pathlib import Path
from typing import Any

from fastapi import FastAPI, File, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from PIL import Image, UnidentifiedImageError

app = FastAPI(title="Roshnai API", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

BASE_DIR = Path(__file__).resolve().parent
YOLO_MODEL = os.getenv("ROSHNAI_YOLO_MODEL", "yolo11n.pt")
CURRENCY_MODEL = BASE_DIR / "currency_model.pt"
OBSTACLE_AREA = 0.55

_yolo_model: Any = None
_currency_model: Any = None

URDU_LABELS = {
    "person": "انسان",
    "bicycle": "سائیکل",
    "car": "گاڑی",
    "motorcycle": "موٹر سائیکل",
    "bus": "بس",
    "truck": "ٹرک",
    "chair": "کرسی",
    "couch": "صوفہ",
    "bed": "بستر",
    "dining table": "میز",
    "bottle": "بوتل",
    "cup": "کپ",
    "book": "کتاب",
    "cell phone": "موبائل فون",
    "laptop": "لیپ ٹاپ",
    "tv": "ٹی وی",
    "door": "دروازہ",
    "dog": "کتا",
    "cat": "بلی",
    "backpack": "بیگ",
    "handbag": "بیگ",
    "umbrella": "چھتری",
    "traffic light": "ٹریفک لائٹ",
    "stop sign": "رکنے کا نشان",
    "bench": "بینچ",
    "potted plant": "پودا",
    "clock": "گھڑی",
    "keyboard": "کی بورڈ",
    "mouse": "ماؤس",
}

DIRECTION_EN = {
    "left": "On your left",
    "center": "Ahead",
    "right": "On your right",
}
DIRECTION_UR = {
    "left": "آپ کی بائیں طرف",
    "center": "سامنے",
    "right": "آپ کی دائیں طرف",
}


async def read_image(file: UploadFile) -> Image.Image:
    data = await file.read()
    if not data:
        raise HTTPException(status_code=400, detail="The photo was empty.")
    try:
        return Image.open(io.BytesIO(data)).convert("RGB")
    except (UnidentifiedImageError, OSError) as exc:
        raise HTTPException(
            status_code=400,
            detail="This file is not a readable photo.",
        ) from exc


def direction_for(center_x: float, width: int) -> str:
    if center_x < width / 3:
        return "left"
    if center_x > width * 2 / 3:
        return "right"
    return "center"


def load_yolo() -> Any:
    global _yolo_model
    if _yolo_model is None:
        try:
            from ultralytics import YOLO
        except ImportError as exc:
            raise HTTPException(
                status_code=503,
                detail="Object detection is not installed on the laptop yet.",
            ) from exc
        _yolo_model = YOLO(YOLO_MODEL)
    return _yolo_model


def detect_objects(image: Image.Image) -> list[dict[str, Any]]:
    """Run YOLO11 and return plain dictionaries for the API and tests."""
    result = load_yolo().predict(image, conf=0.35, verbose=False)[0]
    width, height = image.size
    objects: list[dict[str, Any]] = []

    for box in result.boxes:
        x1, y1, x2, y2 = [float(value) for value in box.xyxy[0].tolist()]
        label = str(result.names[int(box.cls[0])])
        confidence = float(box.conf[0])
        area_ratio = max(0.0, x2 - x1) * max(0.0, y2 - y1) / (width * height)
        objects.append(
            {
                "label": label,
                "confidence": round(confidence, 3),
                "direction": direction_for((x1 + x2) / 2, width),
                "area_ratio": round(area_ratio, 3),
                "box": [round(x1, 1), round(y1, 1), round(x2, 1), round(y2, 1)],
            }
        )
    return sorted(objects, key=lambda item: item["confidence"], reverse=True)


def scene_sentences(objects: list[dict[str, Any]]) -> tuple[str, str, bool]:
    if not objects:
        return (
            "I could not identify a clear object in this photo.",
            "اس تصویر میں کوئی واضح چیز پہچانی نہیں جا سکی۔",
            False,
        )

    close = next(
        (item for item in objects if item["area_ratio"] >= OBSTACLE_AREA),
        None,
    )
    if close is not None:
        label = close["label"]
        urdu_label = URDU_LABELS.get(label, label)
        return (
            f"Stop. A {label} is very close {DIRECTION_EN[close['direction']].lower()}.",
            f"رکیں۔ {DIRECTION_UR[close['direction']]} {urdu_label} بہت قریب ہے۔",
            True,
        )

    seen: set[tuple[str, str]] = set()
    english: list[str] = []
    urdu: list[str] = []
    for item in objects:
        key = (item["label"], item["direction"])
        if key in seen:
            continue
        seen.add(key)
        english.append(f"{DIRECTION_EN[item['direction']]}: {item['label']}")
        urdu.append(
            f"{DIRECTION_UR[item['direction']]} "
            f"{URDU_LABELS.get(item['label'], item['label'])} ہے"
        )
        if len(english) == 5:
            break
    return ". ".join(english) + ".", "۔ ".join(urdu) + "۔", False


@app.get("/health")
def health() -> dict[str, Any]:
    return {
        "status": "ok",
        "service": "Roshnai",
        "currency_model_trained": CURRENCY_MODEL.exists(),
    }


@app.post("/detect")
async def detect(file: UploadFile = File(...)) -> dict[str, Any]:
    image = await read_image(file)
    objects = detect_objects(image)
    sentence_en, sentence_ur, obstacle = scene_sentences(objects)
    return {
        "objects": objects,
        "sentence_en": sentence_en,
        "sentence_ur": sentence_ur,
        "obstacle": obstacle,
    }


@app.post("/obstacle")
async def obstacle(file: UploadFile = File(...)) -> dict[str, Any]:
    image = await read_image(file)
    objects = detect_objects(image)
    sentence_en, sentence_ur, is_obstacle = scene_sentences(objects)
    if not is_obstacle:
        sentence_en = (
            "No very close obstacle was detected in this photo. "
            "Please still move carefully."
        )
        sentence_ur = (
            "اس تصویر میں کوئی بہت قریب رکاوٹ نہیں ملی۔ "
            "پھر بھی احتیاط سے چلیں۔"
        )
    return {
        "objects": objects,
        "sentence_en": sentence_en,
        "sentence_ur": sentence_ur,
        "obstacle": is_obstacle,
    }


@app.post("/currency")
async def currency(file: UploadFile = File(...)) -> dict[str, Any]:
    image = await read_image(file)
    if not CURRENCY_MODEL.exists():
        return {
            "status": "model_not_trained",
            "value": None,
            "sentence_en": "The currency model is not trained yet, so I will not guess the note.",
            "sentence_ur": "کرنسی ماڈل ابھی تربیت یافتہ نہیں ہے، اس لیے میں نوٹ کا اندازہ نہیں لگاؤں گا۔",
            "obstacle": False,
        }

    global _currency_model
    if _currency_model is None:
        try:
            from ultralytics import YOLO
        except ImportError as exc:
            raise HTTPException(
                status_code=503,
                detail="Currency recognition is not installed on the laptop yet.",
            ) from exc
        _currency_model = YOLO(str(CURRENCY_MODEL))

    result = _currency_model.predict(image, verbose=False)[0]
    if result.probs is None:
        raise HTTPException(
            status_code=503,
            detail="The currency file is not a classification model.",
        )
    class_id = int(result.probs.top1)
    confidence = float(result.probs.top1conf)
    value = str(result.names[class_id])
    if confidence < 0.70:
        return {
            "status": "not_sure",
            "value": None,
            "confidence": round(confidence, 3),
            "sentence_en": "I am not sure about this note. Please try again in better light.",
            "sentence_ur": "مجھے اس نوٹ کا یقین نہیں ہے۔ بہتر روشنی میں دوبارہ کوشش کریں۔",
            "obstacle": False,
        }
    return {
        "status": "ok",
        "value": value,
        "confidence": round(confidence, 3),
        "sentence_en": f"This is a {value} rupee note.",
        "sentence_ur": f"یہ {value} روپے کا نوٹ ہے۔",
        "obstacle": False,
    }
