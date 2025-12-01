# AI Scribe Copilot – Attack Capital Challenge

A production-ready medical transcription app that records patient consultations with robust interruption handling, background recording, and secure audio streaming to a backend service.

## 📱 Features

- **Real-time Audio Streaming**
  - Continuous audio recording with chunked uploads
  - Background recording with phone locked/app minimized
  - Network resilience with automatic retries
  - Native microphone access with gain control

- **Interruption Handling**
  - Phone call detection with auto-pause/resume
  - App switching support
  - Network outage handling with local queue
  - Data recovery after phone restarts

- **Native Features**
  - Camera integration for patient photos
  - Native share sheet for session reports
  - Haptic feedback on key actions
  - Dark/light theme support
  - English/Hindi localization

## 📦 Installation

### Prerequisites

- Flutter 3.0.0 or later (tested with `3.13.9`)
- Android Studio / Xcode (for development)
- Docker (for backend deployment, optional)
- Android device/emulator (API 21+ recommended)

### Clone the Repository

```bash
git clone https://github.com/yourusername/ai-scribe-copilot.git
cd ai-scribe-copilot
```

## 🚀 Quick Start

### 1. Backend Setup

#### Option A: Local Development

```bash
cd backend
python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

#### Option B: Docker (Recommended)

```bash
cd backend
docker-compose up --build
```

The backend will be available at `http://localhost:8000`

### 2. Mobile App Setup

1. Update the backend URL in `lib/config/env.dart`:

```dart
class Env {
  // For local development
  // static const String backendBaseUrl = 'http://10.0.2.2:8000';  // Android emulator
  // static const String backendBaseUrl = 'http://localhost:8000';  // iOS simulator
  
  // For production (update with your deployed URL)
  static const String backendBaseUrl = 'YOUR_DEPLOYED_BACKEND_URL';
}
```

2. Install dependencies:

```bash
flutter pub get
```

3. Run the app:

```bash
# For Android
flutter run -d <device_id> --release

# For iOS
flutter run -d <device_id> --release
```

## 📱 Build Release APK

```bash
flutter clean
flutter build apk --release
```

The APK will be available at:
`build/app/outputs/flutter-apk/app-release.apk`

## 📥 Download APK

Download the latest release APK from [GitHub Releases](https://github.com/yourusername/attack_capital/releases) or build it yourself using the instructions above.

## 🌐 Backend API Documentation

[View Full API Documentation](https://docs.google.com/document/d/1hzfry0fg7qQQb39cswEychYMtBiBKDAqIg6LamAKENI/)

### Key Endpoints

- `POST /v1/upload-session` - Start a new recording session
- `POST /v1/get-presigned-url` - Get URL for chunk upload
- `PUT /v1/chunks/{session_id}/{chunk_number}` - Upload audio chunk
- `POST /v1/notify-chunk-uploaded` - Confirm chunk upload
- `GET /v1/patients` - Get patient list
- `POST /v1/add-patient-ext` - Add new patient
- `GET /v1/fetch-session-by-patient/{patient_id}` - Get sessions by patient

## 🚀 Deployment

### Backend Deployment to Render

1. Push your code to a GitHub repository
2. Go to [Render Dashboard](https://dashboard.render.com/)
3. Click "New" → "Web Service"
4. Connect your GitHub repository
5. Configure:
   - Name: `ai-scribe-backend`
   - Region: Choose closest to you
   - Branch: `main`
   - Build Command: `pip install -r requirements.txt`
   - Start Command: `uvicorn app.main:app --host 0.0.0.0 --port $PORT`
6. Click "Create Web Service"

### Android APK Release

1. Generate a keystore (if not exists):
   ```bash
   keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Configure signing in `android/app/build.gradle`

3. Build release APK:
   ```bash
   flutter build appbundle
   # or
   flutter build apk --release
   ```

4. Upload to GitHub Releases

## 📹 Demo Video

[Watch Demo Video](https://www.loom.com/share/your-video-id)

### Key Features Demonstrated:
- Recording with screen lock
- Phone call interruption handling
- Network outage recovery
- App switching
- Theme and language switching

## 🧪 Tested Scenarios

### ✅ Passed Tests

1. **Recording Persistence**
   - Start recording → Lock phone → Unlock after 2 minutes
   - ✅ Recording continues without data loss
   - ✅ Audio chunks are uploaded in the background

2. **Phone Call Interruption**
   - Start recording → Receive call → End call after 1 minute
   - ✅ Auto-pauses on call start
   - ✅ Auto-resumes after call ends
   - ✅ No audio loss during interruption

3. **Network Resilience**
   - Start recording → Enable airplane mode for 1 minute → Disable
   - ✅ Continues recording offline
   - ✅ Queues chunks locally
   - ✅ Automatically uploads when back online

4. **App Switching**
   - Start recording → Open camera → Take photo → Return
   - ✅ Recording continues in background
   - ✅ Returns to same state when app is foregrounded

5. **App Kill/Recovery**
   - Start recording → Kill app → Reopen
   - ✅ Detects incomplete session
   - ✅ Offers to resume recording
   - ✅ Preserves audio data

## 📝 License

MIT License

## 📞 Support

For issues and feature requests, please [open an issue](https://github.com/yourusername/ai-scribe-copilot/issues).

Update `backendBaseUrl` accordingly before building a release.

---

## Flutter – Build Instructions

### Install dependencies

```bash
flutter pub get
```

### Android – Release APK

```bash
flutter build apk --release
```

Upload the generated APK (e.g. to GitHub Releases) and place the download link here:

- **APK download:** _TBD (GitHub Releases URL)_

### iOS – Build for Simulator

```bash
flutter build ios --simulator
```

For a real device / TestFlight, open `ios/Runner.xcworkspace` in Xcode, configure signing, and run/archive as usual.

---

## App Flows

### Onboarding

1. On first launch, you are asked for provider/clinician name.
2. Name is stored locally via `SharedPreferences`.

### Patients & Sessions

- Add patients (name / phone) – stored locally in Hive.
- For each patient, start sessions. Only one active session at a time.
- Sessions persist across app restarts.

### Recording & Uploads

- Recording is **session-aware** – you must start a session first.
- Audio is chunked every few seconds and stored locally.
- BackgroundUploader retries pending/failed chunks with backoff.
- UploadApi requests presigned URLs from the FastAPI stub and uploads chunks.

---

## Loom Demo Checklist

Your demo video should show:

1. **Onboarding** – enter provider name.
2. **Patients** – add a patient and open its detail.
3. **Sessions** – start a session for that patient.
4. **Recording** – start recording, show mic level and gain slider.
5. **Background behavior** – lock screen / switch apps while recording.
6. **Network interruption** – toggle airplane mode on/off and show queued uploads.
7. **Session detail** – show chunk list and upload status for the session.
8. **End session** – confirm and end the session from SessionDetail or RecordingScreen.

---

## Debug / QA

- Settings → Debug → toggle **Verbose upload & connectivity logs**.
- Logs include:
  - Chunk upload attempts, successes, failures.
  - Connectivity changes.
  - Simple analytics print after each successful chunk upload.

---

## Notes

- This project is optimized for demonstration purposes of a resilient medical transcription pipeline.
- All patient/session data is stored locally in Hive for now (no remote DB).
- Auth is stubbed with a local token store and fake refresh.
