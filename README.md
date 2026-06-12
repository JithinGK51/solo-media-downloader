# 🌌 Shadow Monarch Media Hub (Dungen)

An S-Rank premium media downloader, analyzer, and local playback vault. Custom-tailored with a **Solo Leveling / Shadow Monarch Aura** dark aesthetic, this project provides high-performance download queuing and offline media organization.

**Last Updated:** July 3, 2026

---

## 🏗️ System Architecture & Workflow

The application consists of a modern, responsive **Flutter Mobile App** (Frontend) communicating with a high-performance **FastAPI Python Server** (Backend).

```mermaid
graph TD
    A[Flutter App] -->|1. Submit URL| B(FastAPI /api/analyze)
    B -->|2. Return Metadata / formats| A
    A -->|3. Start Download Request| C(FastAPI /api/download)
    C -->|4. Queue Task| D[QueueService Workers]
    D -->|5. Run yt-dlp & FFmpeg| E[Download & Transcode]
    D -->|6. Save to Storage| F[Local Disk /downloads]
    D -.->|7. Real-time updates| G(Websocket /api/ws)
    G -.->|8. Live Progress Stream| A
    A -->|9. Pull Downloaded File| H[Media Vault / Player]
```

---

## ⚡ How It Works Under the Hood

### 1. S-Rank Tool Bootstrapping (Autonomous Dependency Chamber)
When the Python backend starts (`main.py`):
1. **Pip Setup**: It checks if required Python packages (`fastapi`, `uvicorn`, `yt-dlp`, `aiofiles`, etc.) are installed. If any are missing, it triggers pip auto-installation autonomously.
2. **FFmpeg Setup**: It checks for system-wide `ffmpeg`. If missing, it automatically downloads the appropriate platform binary (zipped for Windows, tarball for Linux), extracts it into a local `ffmpeg/` directory, grants execution rights, and registers it to the system environment path.

### 2. URL Metadata Analysis
Users enter media URLs (e.g. YouTube, TikTok, Instagram, Facebook) in the mobile client.
- The request hits `/api/analyze`.
- The backend utilizes `yt-dlp` to extract titles, durations, authors, stream URLs, high-res thumbnails, and available resolutions/bitrates.
- This information is returned in seconds without downloading the media payload yet.

### 3. Task Queue & Worker Threads
Once a download type (Video or Audio) and quality setting are selected:
- A new download task is generated with a unique UUID.
- The task is pushed to the `QueueService` worker thread pool.
- Concurrent workers process tasks, downloading streams with `yt-dlp` and muxing/transcoding them using `ffmpeg` to match requested options (e.g., extracting audio to standard 128kbps or studio-grade 320kbps MP3s; or downloading up to 4K Ultra HD MP4 videos).

### 4. WebSocket Progress Synchronization
- The mobile app establishes a persistent WebSocket connection to `/api/ws`.
- The backend stream broadcasts live stats (download speed, ETA, percent progress, completed sizes, error logs).
- The Flutter application listens to this stream, allowing the UI to show smooth, live progress indicators for active downloads.

### 5. Offline Media Vault & Playback
- Downloaded media files can be streamed/copied to the local device.
- The app features a custom built-in **Video Player** and **Audio Player** with full background playback capability using `just_audio_background`.
- Users can manage, play, delete, and view metadata for all downloaded files offline.

---

## 📂 Project Structure

```text
dungen/
├── lib/                             # FLUTTER FRONTEND
│   ├── main.dart                    # App Entry Point & Player Initializers
│   ├── screens/                     # App Screens
│   │   ├── dashboard_screen.dart    # Link analyzer, active download list & visual HUD
│   │   ├── media_vault_screen.dart  # Offline storage files explorer
│   │   ├── player_screen.dart       # Premium Video & Audio media playback
│   │   ├── settings_screen.dart     # App configurations & download quality pickers
│   │   └── legal/                   # Safety & Legal Compliances
│   │       ├── legal_scaffold.dart  # Unified legal UI wrapper with glassmorphism
│   │       ├── privacy_screen.dart  # Privacy Policy page
│   │       ├── terms_screen.dart    # Terms and Conditions
│   │       ├── content_guidelines.dart # Content Guidelines
│   │       └── ...                  # Data Policy, Disclaimer, Open Source Info
│   └── services/
│       └── api_service.dart         # REST Client & WebSocket Manager
│
├── backend/                         # PYTHON FASTAPI BACKEND
│   ├── main.py                      # Server bootstrap, static folders, lifecycle hooks
│   ├── requirements.txt             # Python Package Dependencies
│   ├── app/
│   │   ├── api/
│   │   │   └── endpoints.py         # REST Router and WebSocket endpoints
│   │   ├── services/
│   │   │   ├── metadata_service.py  # Link extraction & platform resolvers
│   │   │   ├── queue_service.py     # Worker pools & task thread orchestration
│   │   │   └── storage_service.py   # Download folders management
│   │   └── schemas/
│   │       └── download.py          # Pydantic input/output validation models
│   └── data/                        # Active task states & configuration persistence
└── pubspec.yaml                     # Flutter Project Configuration & Packages
```

---

## 🚀 Getting Started

### Prerequisites
- **Frontend**: Flutter SDK (v3.11.5 or newer)
- **Backend**: Python 3.10+ and `pip`

---

### Setup Backend

1. Navigate to the backend directory:
   ```bash
   cd backend
   ```
2. Run the main server application. The server will auto-install dependencies and download FFmpeg if not present:
   ```bash
   python main.py
   ```
3. The server will start on `http://localhost:8000`. You can inspect the API swagger docs at `http://localhost:8000/docs`.

---

### Setup Frontend

1. Ensure the backend is running and you have configured the base API URL in the mobile settings screen or in the API service.
2. In the project root, get Flutter packages:
   ```bash
   flutter pub get
   ```
3. Launch your emulator or connect a physical device, then run:
   ```bash
   flutter run
   ```

---

## 📡 API Reference

### 1. Analyze Link
* **Endpoint:** `POST /api/analyze`
* **Payload:**
  ```json
  {
    "url": "https://www.youtube.com/watch?v=..."
  }
  ```
* **Response:** Metadata payload including title, duration, author, formats, and thumbnail URL.

### 2. Submit Download
* **Endpoint:** `POST /api/download`
* **Payload:**
  ```json
  {
    "url": "https://www.youtube.com/watch?v=...",
    "type": "video",
    "quality": "1080p"
  }
  ```
* **Response:**
  ```json
  {
    "task_id": "8f830a6e-4bdc-44bf-8b2c-68f4e24ef289",
    "title": "Video Title",
    "status": "queued",
    "message": "Download successfully queued."
  }
  ```

### 3. Check All Tasks
* **Endpoint:** `GET /api/tasks`
* **Response:** A JSON list containing the status and progress of all currently queued or completed downloads.

### 4. WebSocket Updates
* **Endpoint:** `WS /api/ws`
* **Description:** Stream JSON updates containing active task states like `"progress"`, `"speed"`, and `"eta"`.

---

## 🛡️ Legal, Safety & Privacy

The app integrates comprehensive legal terms directly accessible in the **Settings Screen** to meet compliance guidelines:
* **Terms of Service**: Usage guidelines.
* **Privacy Policy**: Data collection & security.
* **Content Guidelines**: Guidelines for downloaded media copyright/fair use.
* **Data Policy**: Storage locations, cookies, and network access policies.
* **Disclaimer**: Limitation of liability regarding third-party websites.
* **Open Source Licenses**: Credits and licenses for third-party libraries used in the Flutter frontend and Python backend.
