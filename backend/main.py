import logging
import os
import subprocess
import sys
from contextlib import asynccontextmanager

# pyrefly: ignore [missing-import]
from fastapi import FastAPI
# pyrefly: ignore [missing-import]
from fastapi.middleware.cors import CORSMiddleware
# pyrefly: ignore [missing-import]
from fastapi.staticfiles import StaticFiles


def find_local_ffmpeg() -> str | None:
    # Recursively search the local "ffmpeg" folder for the executable bin directory
    if not os.path.exists("ffmpeg"):
        return None
    for root, dirs, files in os.walk("ffmpeg"):
        for file in files:
            if file.lower() in ("ffmpeg", "ffmpeg.exe"):
                return os.path.abspath(root)
    return None


def bootstrap_dependencies():
    backend_dir = os.path.dirname(os.path.abspath(__file__))
    os.chdir(backend_dir)
    os.makedirs("logs", exist_ok=True)

    # 1. Check and Automate Python package requirements
    requirements_file = "requirements.txt"
    if os.path.exists(requirements_file):
        required_packages = [
            "fastapi",
            "uvicorn",
            "yt_dlp",
            "aiofiles",
            "orjson",
            "pydantic",
            "websockets",
        ]
        missing = False
        for pkg in required_packages:
            try:
                __import__(pkg)
            except ImportError:
                missing = True
                break

        if missing:
            print("=" * 60)
            print("  SHADOW MONARCH MEDIA HUB - DEPENDENCY EXTRACTION CHAMBER")
            print("=" * 60)
            print("[*] Missing dependencies detected. Triggering pip auto-install...")
            try:
                subprocess.check_call(
                    [sys.executable, "-m", "pip", "install", "-r", requirements_file]
                )
                print("[+] All dependencies extracted and configured successfully!")
            except Exception as e:
                print(f"[!] Critical Error: Failed to extract dependencies: {e}")
                sys.exit(1)

    # 2. Check and Automate FFmpeg setup (S-rank dependency)
    import shutil
    ffmpeg_found = shutil.which("ffmpeg") is not None

    if not ffmpeg_found:
        local_ffmpeg_path = find_local_ffmpeg()
        if local_ffmpeg_path:
            os.environ["PATH"] = local_ffmpeg_path + os.pathsep + os.environ["PATH"]
            ffmpeg_found = True

    if not ffmpeg_found:
        print("=" * 60)
        print("  SHADOW MONARCH MEDIA HUB - FFmpeg EXTRACTION CHAMBER (S-RANK)")
        print("=" * 60)
        print("[*] S-Rank Tool Missing: FFmpeg. Triggering autonomous extraction...")
        
        is_windows = sys.platform.startswith("win")
        if is_windows:
            url = "https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip"
            archive_ext = ".zip"
        else:
            url = "https://johnvansickle.com/ffmpeg/releases/ffmpeg-release-amd64-static.tar.xz"
            archive_ext = ".tar.xz"

        temp_archive = f"ffmpeg_temp{archive_ext}"
        try:
            import urllib.request
            req = urllib.request.Request(
                url,
                headers={'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'}
            )
            print(f"[*] Commencing link transfer from: {url}")
            with urllib.request.urlopen(req) as response, open(temp_archive, "wb") as out_file:
                total_size = int(response.headers.get("content-length", 0))
                downloaded = 0
                chunk_size = 1024 * 1024  # 1MB chunks
                while True:
                    chunk = response.read(chunk_size)
                    if not chunk:
                        break
                    out_file.write(chunk)
                    downloaded += len(chunk)
                    if total_size > 0:
                        percent = (downloaded / total_size) * 100
                        print(f"[*] Shadow extraction progress: {percent:.1f}% ({downloaded / (1024*1024):.1f} MB / {total_size / (1024*1024):.1f} MB)", end="\r")
                    else:
                        print(f"[*] Shadow extraction progress: {downloaded / (1024*1024):.1f} MB downloaded", end="\r")
            print("\n[+] Direct download of FFmpeg archive succeeded.")
            
            print("[*] Commencing parsing and layout extraction...")
            os.makedirs("ffmpeg", exist_ok=True)
            if is_windows:
                import zipfile
                with zipfile.ZipFile(temp_archive, 'r') as zip_ref:
                    zip_ref.extractall("ffmpeg")
            else:
                import tarfile
                with tarfile.open(temp_archive, "r:xz") as tar_ref:
                    tar_ref.extractall("ffmpeg")

            # Clean up temp file
            if os.path.exists(temp_archive):
                os.remove(temp_archive)

            # Locate local executable path and register it
            local_ffmpeg_path = find_local_ffmpeg()
            if local_ffmpeg_path:
                os.environ["PATH"] = local_ffmpeg_path + os.pathsep + os.environ["PATH"]
                
                # Make sure the binary is executable on Linux/Mac
                if not is_windows:
                    for filename in ("ffmpeg", "ffprobe"):
                        binary_path = os.path.join(local_ffmpeg_path, filename)
                        if os.path.exists(binary_path):
                            os.chmod(binary_path, 0o755)

                print("[+] Shadow extraction complete. FFmpeg has risen and is registered to PATH!")
            else:
                print("[!] Error: Could not locate FFmpeg binary within the extracted package.")
        except Exception as e:
            print(f"[!] Extraction Failed: Could not autonomously retrieve FFmpeg: {e}")
            print("[!] Fallback: Please manually download FFmpeg and set it in your system PATH.")
            if os.path.exists(temp_archive):
                try:
                    os.remove(temp_archive)
                except Exception:
                    pass


bootstrap_dependencies()

# pyrefly: ignore [missing-import]
import uvicorn  # noqa: E402

from app.api.endpoints import router as api_router  # noqa: E402
from app.services.queue_service import QueueService  # noqa: E402
from app.services.storage_service import StorageService  # noqa: E402

os.makedirs("logs", exist_ok=True)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler("logs/backend.log", encoding="utf-8"),
        logging.FileHandler("logs/download.log", encoding="utf-8"),
        logging.FileHandler("logs/error.log", encoding="utf-8"),
    ],
)
logger = logging.getLogger("main")


@asynccontextmanager
async def lifespan(app: FastAPI):
    logger.info("Initializing Storage Directories...")
    StorageService.initialize_directories()

    logger.info("Starting Queue Worker Threads...")
    await QueueService.start_workers(count=2)

    logger.info("Shadow Monarch Media Hub Backend initialized successfully!")
    yield

    logger.info("Stopping Queue Worker Threads...")
    await QueueService.stop_workers()
    logger.info("Backend shut down complete.")


app = FastAPI(
    title="Shadow Monarch Media Hub API",
    description="High performance Solo Leveling themed download engine and metadata analyzer.",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(api_router)

StorageService.initialize_directories()
app.mount(
    "/downloads/video",
    StaticFiles(directory=StorageService.get_path("video")),
    name="video_downloads",
)
app.mount(
    "/downloads/audio",
    StaticFiles(directory=StorageService.get_path("audio")),
    name="audio_downloads",
)
app.mount(
    "/downloads/thumbnails",
    StaticFiles(directory=StorageService.get_path("thumbnails")),
    name="thumbnails_downloads",
)


@app.get("/")
def read_root():
    return {
        "status": "online",
        "app": "Shadow Monarch Media Hub Backend",
        "theme": "Solo Leveling / Shadow Monarch Aura",
        "supported_platforms": ["youtube", "instagram", "facebook", "tiktok", "direct"],
    }


if __name__ == "__main__":
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
