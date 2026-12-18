# Roshnai

Roshnai means light. It is a Flutter app that helps a blind person hear
what the phone camera sees, in English or Urdu.

Design rule: sound first, touch second, reading last. If a feature needs
eyes to use it, it is a bug.

## What is built

- Scene: YOLO11 object detection with left, ahead and right direction
- Read text: Google ML Kit on the phone for English and Latin printed text
- Obstacle: a stop warning when a detected object fills most of the photo
- Currency: the full app and API path, with an honest stop until a real
  trained Pakistani currency model exists
- Large touch targets, spoken mode changes, spoken errors, vibration for
  a close obstacle, and English and Urdu speech

Currency never guesses. Until `backend/currency_model.pt` exists, the app
says the currency model is not trained yet. A trained classifier must also
reach the confidence limit in the backend before a value is spoken.

## Run it

Extract the project to a simple folder, for example `C:\flutter_projects\roshnai`
on Windows or `~/flutter_projects/roshnai` on a Mac. Avoid OneDrive.

First set the laptop address in one place only: `lib/config.dart`.
Use the laptop current Wi-Fi IPv4 address and port 8000. The Pixel 7 and
laptop must be on the same Wi-Fi. Do not use 127.0.0.1 on the phone.

Terminal 1, backend, from the project root:

```text
cd backend
python -m venv .venv
```

Activate the environment. On Windows PowerShell:

```text
.venv\Scripts\Activate.ps1
```

On a Mac:

```text
source .venv/bin/activate
```

Then:

```text
python -m pip install -r requirements.txt
python -m uvicorn main:app --host 0.0.0.0 --port 8000
```

The first scene or text scan can take longer because the model files may
download and load. Keep Terminal 1 open.

Terminal 2, Flutter, from the project root, with the Pixel 7 connected by
USB and USB debugging allowed:

```text
flutter pub get
flutter analyze
flutter run
```

Allow camera permission on the phone. Urdu speech also needs an Urdu voice
installed in the phone text to speech settings.

## Material import note

This code uses the standard `package:flutter/material.dart`, kept in one
place in `lib/ui.dart`. If your newer Flutter setup requires
`package:material_ui/material_ui.dart`, change only the export line in
`lib/ui.dart`. Do not mix the two libraries.

## Honest limits

- This version scans one photo at a time. It is not continuous live video.
- Obstacle warning is based on how much of the photo an object fills. It is
  not a distance sensor and must not replace a cane or human judgement.
- YOLO11 and ML Kit can miss or misread things in poor light.
- Urdu printed text reading is not included in the Python 3.15 version.
  EasyOCR dependencies do not have Python 3.15 Mac packages yet.
- Pakistani currency needs real training photos and a trained model before
  any value can be spoken.
- Camera, voice, Wi-Fi address and real model behaviour must be tested on
  the physical Pixel 7.

## Tests

Flutter:

```text
flutter analyze
flutter test
```

Backend API logic, without downloading the large AI libraries:

```text
cd backend
python -m pip install -r requirements-test.txt
python -m pytest -q
```

The backend tests replace the model functions. They prove the API,
direction, obstacle and currency safety logic. They do not
prove YOLO or ML Kit accuracy.
