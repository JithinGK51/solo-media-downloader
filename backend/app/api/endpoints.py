import json
import logging
import os
import time
import uuid
from typing import Any, Dict, List

from fastapi import APIRouter, HTTPException, WebSocket, WebSocketDisconnect, status, BackgroundTasks
from fastapi.responses import FileResponse

from app.schemas.download import AnalyzeRequest, AnalyzeResponse, DownloadRequest, DownloadResponse
from app.services.metadata_service import MetadataService
from app.services.queue_service import QueueService
from app.services.storage_service import StorageService

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api")


async def _read_json_file(filename: str) -> Any:
    file_path = os.path.join(StorageService.get_path("data"), filename)
    if not os.path.exists(file_path):
        return [] if filename != "settings.json" else {}
    try:
        with open(file_path, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return [] if filename != "settings.json" else {}


async def _write_json_file(filename: str, data: Any):
    file_path = os.path.join(StorageService.get_path("data"), filename)
    try:
        with open(file_path, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2)
    except Exception as e:
        logger.error("Failed to write file %s: %s", filename, e)


@router.post("/analyze", response_model=AnalyzeResponse)
async def analyze_url(request: AnalyzeRequest):
    try:
        return await MetadataService.get_metadata(request.url)
    except Exception as e:
        logger.exception("Exception raised in /analyze endpoint for URL %s:", request.url)
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))


@router.post("/download", response_model=DownloadResponse)
async def start_download(request: DownloadRequest):
    try:
        metadata = await MetadataService.get_metadata(request.url)
        task_id = str(uuid.uuid4())

        task_data = {
            "task_id": task_id,
            "title": metadata["title"],
            "url": request.url,
            "type": request.type,
            "quality": request.quality,
            "format_id": request.format_id,
            "status": "queued",
            "progress": 0.0,
            "speed": "0 KB/s",
            "eta": "Unknown",
            "error": None,
            "file_path": None,
            "play_url": None,
            "file_size": 0,
            "thumbnail": metadata.get("thumbnail", ""),
            "author": metadata.get("author", "Unknown"),
            "duration": metadata.get("duration", 0),
            "timestamp": int(time.time()),
        }

        await QueueService.add_task(task_id, task_data)

        return DownloadResponse(
            task_id=task_id,
            title=metadata["title"],
            status="queued",
            message="Download successfully queued.",
        )
    except Exception as e:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))


@router.get("/tasks", response_model=List[Dict[str, Any]])
async def get_all_tasks():
    return QueueService.get_all_tasks()


@router.get("/tasks/{task_id}", response_model=Dict[str, Any])
async def get_task_status(task_id: str):
    task = QueueService.get_task(task_id)
    if not task:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Task with ID {task_id} not found.",
        )
    return task


@router.post("/tasks/{task_id}/cancel", response_model=Dict[str, Any])
async def cancel_task(task_id: str):
    task = QueueService.get_task(task_id)
    if not task:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Task with ID {task_id} not found.",
        )

    if task["status"] in ("completed", "failed", "cancelled"):
        return {"status": task["status"], "message": "Task already terminated."}

    await QueueService.cancel_task(task_id)
    return {"status": "cancelled", "message": "Task successfully marked as cancelled."}


@router.post("/tasks/{task_id}/retry", response_model=Dict[str, Any])
async def retry_task(task_id: str):
    ok = await QueueService.retry_task(task_id)
    if not ok:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Task cannot be retried.",
        )
    return {"status": "queued", "message": "Task re-queued."}


@router.post("/tasks/{task_id}/cleanup", response_model=Dict[str, Any])
async def cleanup_task(task_id: str):
    task = QueueService.get_task(task_id)
    file_path = None
    if task:
        file_path = task.get("file_path")
    
    if not file_path:
        history = await _read_json_file("history.json")
        for entry in history:
            if entry.get("id") == task_id or entry.get("task_id") == task_id:
                file_path = entry.get("file_path")
                break

    if file_path and os.path.exists(file_path):
        try:
            os.remove(file_path)
            logger.info("Cleaned up server file for task %s: %s", task_id, file_path)
            
            if task:
                await QueueService.update_task(task_id, {"file_path": None, "play_url": None})
            
            history = await _read_json_file("history.json")
            updated_history = []
            for entry in history:
                if entry.get("id") == task_id or entry.get("task_id") == task_id:
                    entry["file_path"] = None
                    entry["play_url"] = None
                updated_history.append(entry)
            await _write_json_file("history.json", updated_history)
            
            return {"status": "success", "message": "Backend file successfully cleaned up."}
        except Exception as e:
            logger.error("Failed to delete file %s: %s", file_path, e)
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Failed to delete backend file: {e}",
            )
    return {"status": "success", "message": "No backend file to clean up."}

@router.post("/tasks/{task_id}/delete", response_model=Dict[str, Any])
async def delete_task_endpoint(task_id: str):
    ok = await QueueService.delete_task(task_id)
    if not ok:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Task with ID {task_id} not found."
        )
    return {"status": "success", "message": "Task and files deleted successfully."}


def remove_file(path: str):
    if os.path.exists(path):
        try:
            os.remove(path)
            logger.info("Successfully removed ephemeral file: %s", path)
        except Exception as e:
            logger.error("Error removing ephemeral file %s: %s", path, e)


@router.get("/tasks/{task_id}/stream")
async def stream_task_file(task_id: str, background_tasks: BackgroundTasks):
    task = QueueService.get_task(task_id)
    file_path = None
    if task:
        file_path = task.get("file_path")
        
    if not file_path:
        history = await _read_json_file("history.json")
        for entry in history:
            if entry.get("id") == task_id or entry.get("task_id") == task_id:
                file_path = entry.get("file_path")
                break
                
    if not file_path or not os.path.exists(file_path):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Requested file not found on server or already cleaned up.",
        )
        
    filename = os.path.basename(file_path)
    background_tasks.add_task(remove_file, file_path)
    
    if task:
        await QueueService.update_task(task_id, {"file_path": None, "play_url": None})
    
    history = await _read_json_file("history.json")
    updated_history = []
    for entry in history:
        if entry.get("id") == task_id or entry.get("task_id") == task_id:
            entry["file_path"] = None
            entry["play_url"] = None
        updated_history.append(entry)
    await _write_json_file("history.json", updated_history)

    return FileResponse(
        path=file_path,
        filename=filename,
        media_type="application/octet-stream",
    )


@router.get("/downloads", response_model=List[Dict[str, Any]])
async def get_downloads():
    data = await _read_json_file("downloads.json")
    return data if isinstance(data, list) else []


@router.get("/favorites", response_model=List[Dict[str, Any]])
async def get_favorites():
    return []


@router.post("/favorites")
async def save_favorites(favorites: List[Dict[str, Any]]):
    return {"status": "success", "message": "No-op on server."}


@router.get("/history", response_model=List[Dict[str, Any]])
async def get_history():
    return []


@router.post("/history")
async def save_history(history: List[Dict[str, Any]]):
    return {"status": "success", "message": "No-op on server."}


@router.get("/settings", response_model=Dict[str, Any])
async def get_settings():
    settings = await _read_json_file("settings.json")
    if not settings:
        return {
            "download_folder": "default",
            "default_audio_quality": "320kbps",
            "default_video_quality": "1080p",
            "auto_backup": False,
            "theme": "solo_leveling_dark",
        }
    if isinstance(settings, list) and settings:
        return settings[0]
    return settings


@router.post("/settings")
async def save_settings(settings: Dict[str, Any]):
    await _write_json_file("settings.json", settings)
    return {"status": "success", "message": "Settings updated successfully."}


@router.get("/storage/space")
async def get_storage_space():
    return StorageService.check_free_space()


@router.websocket("/ws")
async def websocket_progress_endpoint(websocket: WebSocket):
    await websocket.accept()
    await QueueService.register_connection(websocket)
    try:
        while True:
            data = await websocket.receive_text()
            if data == "ping":
                await websocket.send_text("pong")
    except WebSocketDisconnect:
        await QueueService.unregister_connection(websocket)
    except Exception as e:
        logger.error("WebSocket error: %s", e)
        await QueueService.unregister_connection(websocket)
