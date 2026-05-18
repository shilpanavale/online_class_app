# Online Class App — Flutter + LiveKit

Live streaming class app. Teacher broadcasts, students watch, joined students list shown after class.

---

## Setup (3 steps only)

### Step 1 — Get LiveKit Cloud credentials (free)

1. Go to **https://cloud.livekit.io** and sign up (free)
2. Click **New Project**
3. Go to **Settings** → copy:
   - WebSocket URL  (looks like `wss://your-project-xxxx.livekit.cloud`)
   - API Key        (looks like `APIxxxxxxxxxxxxxxx`)
   - API Secret     (long string)

### Step 2 — Paste credentials into the app

Open `lib/services/livekit_service.dart` and replace these 3 lines:

```dart
static const String _livekitUrl = 'wss://YOUR_PROJECT.livekit.cloud';
static const String _apiKey     = 'YOUR_API_KEY';
static const String _apiSecret  = 'YOUR_API_SECRET';
```

### Step 3 — Run

```bash
flutter pub get
flutter run
```

---

## How to demo

1. **Device 1** → select **Teacher** → enter name + room name (e.g. `demo-class`) → tap **Start Class**
2. **Device 2** → select **Student** → enter name + same room name (`demo-class`) → tap **Join Class**
3. Device 2 sees the teacher's live video
4. On Device 1, tap the **people icon** (top right) to see the joined students list

Both devices need internet. No WiFi pairing required.

---

## Project structure

```
lib/
├── main.dart                        # App entry, routing
├── screens/
│   ├── home_screen.dart             # Role selection + room entry
│   ├── teacher_live_screen.dart     # Teacher broadcast UI
│   └── student_watch_screen.dart    # Student watch UI
├── services/
│   └── livekit_service.dart         # LiveKit connection + token
└── widgets/
    ├── participant_tile.dart         # Video renderer
    └── joined_students_sheet.dart   # Students list bottom sheet
```

---

## Cost

| | |
|---|---|
| LiveKit Cloud free tier | 5,000 minutes/month |
| Beyond free tier | ~$0.00045/min per participant |
| For a demo | **completely free** |

---

## Note

This uses client-side token generation (API secret is in the app) — fine for demos.
For production, move token generation to a backend server.
