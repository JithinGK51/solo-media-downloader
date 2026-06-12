import asyncio
import logging
from typing import Any, Dict, List, Optional, Set

from fastapi import WebSocket

logger = logging.getLogger(__name__)


class QueueService:
    tasks: Dict[str, Dict[str, Any]] = {}
    queue: asyncio.Queue = asyncio.Queue()
    workers: List[asyncio.Task] = []
    connections: Set[WebSocket] = set()
    cancelled_tasks: Set[str] = set()

    @classmethod
    def is_cancelled(cls, task_id: str) -> bool:
        return task_id in cls.cancelled_tasks

    @classmethod
    async def add_task(cls, task_id: str, task_data: Dict[str, Any]):
        cls.cancelled_tasks.discard(task_id)
        cls.tasks[task_id] = task_data
        await cls.queue.put(task_id)
        await cls.broadcast_task_update(task_id)
        await cls._persist_downloads_json()

    @classmethod
    async def update_task(cls, task_id: str, updates: Dict[str, Any]):
        if task_id in cls.tasks:
            cls.tasks[task_id].update(updates)
            await cls.broadcast_task_update(task_id)
            await cls._persist_downloads_json()

    @classmethod
    def get_task(cls, task_id: str) -> Optional[Dict[str, Any]]:
        return cls.tasks.get(task_id)

    @classmethod
    def get_all_tasks(cls) -> List[Dict[str, Any]]:
        return list(cls.tasks.values())

    @classmethod
    async def register_connection(cls, websocket: WebSocket):
        cls.connections.add(websocket)

    @classmethod
    async def unregister_connection(cls, websocket: WebSocket):
        cls.connections.discard(websocket)

    @classmethod
    async def broadcast_task_update(cls, task_id: str):
        task = cls.get_task(task_id)
        if not task or not cls.connections:
            return

        disconnected = set()
        for conn in cls.connections:
            try:
                await conn.send_json({"event": "task_update", "data": task})
            except Exception:
                disconnected.add(conn)

        for conn in disconnected:
            cls.connections.discard(conn)

    @classmethod
    async def cancel_task(cls, task_id: str) -> bool:
        task = cls.get_task(task_id)
        if not task:
            return False
        if task["status"] in ("completed", "failed", "cancelled"):
            return False
        cls.cancelled_tasks.add(task_id)
        await cls.update_task(
            task_id,
            {
                "status": "cancelled",
                "speed": "0 KB/s",
                "eta": "00:00",
            },
        )
        return True

    @classmethod
    async def retry_task(cls, task_id: str) -> bool:
        task = cls.get_task(task_id)
        if not task or task["status"] not in ("failed", "cancelled"):
            return False
        cls.cancelled_tasks.discard(task_id)
        await cls.update_task(
            task_id,
            {
                "status": "queued",
                "progress": 0.0,
                "speed": "0 KB/s",
                "eta": "Unknown",
                "error": None,
            },
        )
        await cls.queue.put(task_id)
        return True
    @classmethod
    async def broadcast_task_deleted(cls, task_id: str):
        if not cls.connections:
            return

        disconnected = set()
        for conn in cls.connections:
            try:
                await conn.send_json({"event": "task_deleted", "task_id": task_id})
            except Exception:
                disconnected.add(conn)

        for conn in disconnected:
            cls.connections.discard(conn)

    @classmethod
    async def delete_task(cls, task_id: str) -> bool:
        import os
        task = cls.tasks.pop(task_id, None)
        if not task:
            return False
        
        cls.cancelled_tasks.discard(task_id)
        
        # Delete download file if it exists
        file_path = task.get("file_path")
        if file_path and os.path.exists(file_path):
            try:
                os.remove(file_path)
            except Exception:
                pass
                
        await cls._persist_downloads_json()
        await cls.broadcast_task_deleted(task_id)
        return True


    @classmethod
    async def _persist_downloads_json(cls):
        import json
        import os

        from app.services.storage_service import StorageService

        active = [
            t
            for t in cls.tasks.values()
            if t.get("status") in ("queued", "downloading", "paused")
        ]
        path = os.path.join(StorageService.get_path("data"), "downloads.json")
        try:
            with open(path, "w", encoding="utf-8") as f:
                json.dump(active, f, indent=2)
        except Exception as e:
            logger.error("Failed to write downloads.json: %s", e)

    @classmethod
    async def start_workers(cls, count: int = 2):
        from app.services.download_service import DownloadService

        async def worker():
            while True:
                task_id = await cls.queue.get()
                try:
                    task = cls.get_task(task_id)
                    if not task:
                        continue
                    if cls.is_cancelled(task_id) or task["status"] == "cancelled":
                        continue
                    if task["status"] == "queued":
                        await DownloadService.process_download(task_id)
                except Exception as e:
                    logger.exception("Worker failed on task %s: %s", task_id, e)
                finally:
                    cls.queue.task_done()

        for _ in range(count):
            cls.workers.append(asyncio.create_task(worker()))

    @classmethod
    async def stop_workers(cls):
        for worker in cls.workers:
            worker.cancel()
        cls.workers.clear()
