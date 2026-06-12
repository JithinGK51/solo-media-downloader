from pydantic import BaseModel, HttpUrl
from typing import Optional, List, Dict, Any

class AnalyzeRequest(BaseModel):
    url: str

class FormatInfo(BaseModel):
    format_id: Optional[str] = None
    ext: Optional[str] = None
    resolution: Optional[str] = None
    filesize: Optional[int] = 0
    vcodec: Optional[str] = None
    acodec: Optional[str] = None

class AnalyzeResponse(BaseModel):
    title: str
    thumbnail: str
    duration: int
    author: str
    formats: List[Dict[str, Any]]
    url: str
    platform: str

class DownloadRequest(BaseModel):
    url: str
    type: str # "video" or "audio"
    quality: str # e.g. "1080p", "720p", "320kbps", "192kbps"
    format_id: Optional[str] = None

class DownloadResponse(BaseModel):
    task_id: str
    title: str
    status: str
    message: str

class TaskStatus(BaseModel):
    task_id: str
    title: str
    url: str
    type: str
    quality: str
    status: str # "queued", "downloading", "completed", "failed", "cancelled"
    progress: float # 0.0 to 100.0
    speed: str # e.g., "1.2 MB/s"
    eta: str # e.g., "00:45"
    error: Optional[str] = None
    file_path: Optional[str] = None
    file_size: Optional[int] = 0
