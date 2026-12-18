"""API logic tests.

The model functions are replaced in these tests so the API can be checked
without downloading YOLO. These tests do not measure model
accuracy. Real model and Pixel 7 testing is still required.
"""

import io

from fastapi.testclient import TestClient
from PIL import Image

import main

client = TestClient(main.app)


def photo():
    data = io.BytesIO()
    Image.new("RGB", (300, 200), "white").save(data, format="JPEG")
    data.seek(0)
    return {"file": ("test.jpg", data, "image/jpeg")}


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_direction_logic():
    assert main.direction_for(20, 300) == "left"
    assert main.direction_for(150, 300) == "center"
    assert main.direction_for(280, 300) == "right"


def test_detect_speaks_direction(monkeypatch):
    monkeypatch.setattr(
        main,
        "detect_objects",
        lambda image: [
            {
                "label": "chair",
                "confidence": 0.9,
                "direction": "left",
                "area_ratio": 0.2,
                "box": [0, 0, 80, 100],
            }
        ],
    )
    response = client.post("/detect", files=photo())
    assert response.status_code == 200
    assert response.json()["sentence_en"] == "On your left: chair."
    assert "کرسی" in response.json()["sentence_ur"]


def test_close_object_is_obstacle(monkeypatch):
    monkeypatch.setattr(
        main,
        "detect_objects",
        lambda image: [
            {
                "label": "chair",
                "confidence": 0.9,
                "direction": "center",
                "area_ratio": 0.7,
                "box": [0, 0, 280, 190],
            }
        ],
    )
    response = client.post("/obstacle", files=photo())
    assert response.status_code == 200
    assert response.json()["obstacle"] is True
    assert response.json()["sentence_en"].startswith("Stop.")


def test_currency_does_not_guess_without_model(monkeypatch, tmp_path):
    monkeypatch.setattr(main, "CURRENCY_MODEL", tmp_path / "missing.pt")
    response = client.post("/currency", files=photo())
    assert response.status_code == 200
    assert response.json()["status"] == "model_not_trained"
    assert response.json()["value"] is None


def test_invalid_photo_is_rejected():
    response = client.post(
        "/detect",
        files={"file": ("bad.txt", io.BytesIO(b"not a photo"), "text/plain")},
    )
    assert response.status_code == 400
