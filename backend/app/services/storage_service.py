import os
import shutil
import tempfile
from typing import Any, Dict


class StorageService:
    BASE_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

    STORAGE_PATHS = {
        "video": os.path.join(tempfile.gettempdir(), "purplehole_video"),
        "audio": os.path.join(tempfile.gettempdir(), "purplehole_audio"),
        "temp": os.path.join(tempfile.gettempdir(), "purplehole_temp"),
        "cache": os.path.join(tempfile.gettempdir(), "purplehole_cache"),
        "thumbnails": os.path.join(tempfile.gettempdir(), "purplehole_thumbnails"),
        "data": os.path.join(BASE_DIR, "data"),
        "logs": os.path.join(BASE_DIR, "logs"),
    }

    @classmethod
    def initialize_directories(cls):
        for path in cls.STORAGE_PATHS.values():
            os.makedirs(path, exist_ok=True)

    @classmethod
    def get_path(cls, folder_type: str) -> str:
        return cls.STORAGE_PATHS.get(folder_type, cls.BASE_DIR)

    @classmethod
    def build_play_url(cls, task_id: str) -> str:
        return f"/api/tasks/{task_id}/stream"

    @classmethod
    def check_free_space(cls) -> Dict[str, Any]:
        total, used, free = shutil.disk_usage(cls.BASE_DIR)
        return {
            "total": total,
            "used": used,
            "free": free,
            "percentage_free": round((free / total) * 100, 2) if total else 0,
        }

    @classmethod
    def is_duplicate(cls, file_name: str, folder_type: str) -> bool:
        folder = cls.get_path(folder_type)
        return os.path.exists(os.path.join(folder, file_name))
