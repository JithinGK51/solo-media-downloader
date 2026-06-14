# 🌌 Shadow Monarch Media Hub (Dungen)

An S-Rank premium media downloader, analyzer, and local playback vault. Custom-tailored with a **Solo Leveling / Shadow Monarch Aura** dark aesthetic, this project provides high-performance download queuing and offline media organization.

Developed with pride by **[Jithingk51](https://github.com/JithinGK51)**.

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

## 🛡️ Repository Exclusions & Dynamic Bootstrapping

To keep the repository lightweight and cross-platform, several folders are excluded from Git via `.gitignore`. The system is designed to **autonomously bootstrap** these dependencies upon running the backend for the first time:

### 1. Why certain folders are not in this Git repo:
* **`backend/.venv/` (Python Virtual Environment)**: Contains local installations of libraries (FastAPI, uvicorn, etc.) built specifically for the host OS. These are resolved dynamically from `requirements.txt`.
* **`backend/ffmpeg/` (FFmpeg Binaries)**: These are heavy (80MB+) binaries. Committing them would slow down Git operations. The backend handles this dynamically.
* **`backend/logs/` & `backend/data/`**: These folders contain runtime logs and local databases (like user history and downloads lists). We track the folder structures using empty `.gitkeep` files, but ignore the actual log/json data to protect user privacy.

### 2. How the system bootstraps from scratch:
When you run the backend server (`python main.py`):
1. **Dependency Extraction**: The script scans `requirements.txt` and automatically installs missing Python packages using `pip`.
2. **FFmpeg S-Rank Extraction**:
   * It checks if `ffmpeg` is installed in the system PATH.
   * If missing, it checks for a local `ffmpeg/` folder.
   * If that is also missing, it **autonomously downloads** the correct binary for your OS:
     * **Windows**: Latest release from [BtbN/FFmpeg-Builds](https://github.com/BtbN/FFmpeg-Builds) (ZIP).
     * **Linux/Mac**: Static builds from [John Van Sickle](https://johnvansickle.com/ffmpeg/) (tar.xz).
   * It extracts the archive, marks the binaries as executable (on Linux/Mac), and registers the path directly into the server's environment `PATH` at runtime.

---

## 🚀 How to Setup From Scratch

Follow these steps to set up and run the project on your machine:

### Prerequisites
* **Python 3.10+** (Ensure it is added to your system PATH)
* **Flutter SDK** (v3.11.5 or newer)
* An Android emulator, iOS simulator, or physical debugging device.

---

### Step 1: Clone the Repository
```bash
git clone https://github.com/JithinGK51/solo-media-downloader.git
cd solo-media-downloader
```

### Step 2: Launch the Backend (Automatic Setup)
1. Navigate to the backend directory:
   ```bash
   cd backend
   ```
2. Run the main file. **Do not create virtual environments manually; the script will bootstrap everything**:
   ```bash
   python main.py
   ```
3. The server will start at `http://localhost:8000`. You can verify it is running by checking the API documentation in your browser at `http://localhost:8000/docs`.

### Step 3: Run the Flutter Frontend
1. Open a new terminal in the project root directory (`solo-media-downloader`).
2. Fetch Flutter packages:
   ```bash
   flutter pub get
   ```
3. Connect your device or start an emulator.
4. Run the application:
   ```bash
   flutter run
   ```
   *(Note: The app will automatically connect to your local backend on `http://10.0.2.2:8000` for Android emulators or `http://localhost:8000` for desktop/iOS runtimes).*

---

## 📂 Project Structure

```text
solo-media-downloader/
├── lib/                             # FLUTTER FRONTEND
│   ├── main.dart                    # App Entry Point & Playback Initializers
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
│       ├── api_service.dart         # REST Client & WebSocket Manager
│       └── local_media_store.dart   # Scoped Storage & local data.json persistence manager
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

## 🌟 S-Rank Core Features & Google Play Console Readiness

This project implements advanced engineering practices to be fully compatible with modern Google Play Console policies and Scoped Storage requirements:

### 1. Zero-Permission Scoped Storage (`Android/media/`)
* **Visible User Vault**: Media files, thumbnails, and databases are saved directly to `/storage/emulated/0/Android/media/com.dungen.shadow51.dungen/dungen/` on Android.
* **No Permission Dialogs**: Relocating storage from public directories to the app's media path eliminates the need for broad storage access permissions. The app runs without triggering Android permission popups, ensuring instant compliance with Google Play Store Scoped Storage policies.
* **Auto-Discovery & Gallery Integration**: Downloaded videos and audios are automatically scanned by the Android Media Store, making them immediately playable in the user's default gallery, music players, and files app.
* **Complete App Uninstall Cleanup**: Android automatically cleans up the directory when the app is uninstalled, ensuring no leftover junk files.

### 2. Dual-Layer Redundant Metadata Cache (`data.json` + SharedPreferences)
* **Metadata Persistence**: Download states, file qualities, play urls, and formats are logged to a public `data.json` file in the scoped storage directory.
* **Data Recovery**: Clearing application cache, reinstalling the app, or updating to a new version will **not** lose your local download history. On launch, the app automatically scans and merges `data.json` with the app's internal database cache (`SharedPreferences`).

### 3. Bulletproof Delete Synchronization (No Resurrections)
* **Permanent Erasure**: Deleting a task inside the app permanently deletes:
  1. The physical media file (mp3/mp4) on storage.
  2. The associated thumbnail image.
  3. The item's entry in `data.json` and `SharedPreferences`.
  4. The task from the backend server queue.
* **Singleton State Guard**: Utilizes a global singleton set (`deletedTaskIds`) to block race conditions and prevent WebSockets or background updates from resurrecting deleted cards.

### 4. Adaptive Wrap Layouts
* **Layout Safeguards**: Horizontal details sections (like download status, speed tracker, and local storage badges) use a responsive `Wrap` layout to prevent `RenderFlex` overflows on narrow device screens or larger system accessibility fonts.

---

## 🛡️ Legal, Safety & Privacy

The app integrates comprehensive legal terms directly accessible in the **Settings Screen** to meet compliance guidelines:
* **Terms of Service**: Usage guidelines.
* **Privacy Policy**: Data collection & security.
* **Content Guidelines**: Guidelines for downloaded media copyright/fair use.
* **Data Policy**: Storage locations, cookies, and network access policies.
* **Disclaimer**: Limitation of liability regarding third-party websites.
* **Open Source Licenses**: Credits and licenses for third-party libraries used in the Flutter frontend and Python backend.
