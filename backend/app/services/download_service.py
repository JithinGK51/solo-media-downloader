import os
import re
import json
import logging
import asyncio

import yt_dlp

from app.services.storage_service import StorageService
from app.services.queue_service import QueueService
from app.services.conversion_service import ConversionService

logger = logging.getLogger(__name__)


class DownloadService:
    @staticmethod
    def parse_progress_percentage(percent_str: str) -> float:
        try:
            cleaned = re.sub(r"\x1b\[[0-9;]*m", "", percent_str)
            match = re.search(r"([0-9.]+)%", cleaned)
            if match:
                return float(match.group(1))
        except Exception:
            pass
        return 0.0

    @staticmethod
    async def process_download(task_id: str):
        task = QueueService.get_task(task_id)
        if not task or QueueService.is_cancelled(task_id):
            return

        url = task["url"]
        download_type = task["type"]
        quality = task["quality"]
        format_id = task.get("format_id")

        await QueueService.update_task(task_id, {"status": "downloading", "progress": 0.0})

        loop = asyncio.get_event_loop()
        video_dir = StorageService.get_path("video")
        audio_dir = StorageService.get_path("audio")

        def progress_hook(d):
            if QueueService.is_cancelled(task_id):
                raise Exception("Download cancelled by user")

            if d["status"] == "downloading":
                percent_str = d.get("_percent_str", "0.0%")
                percentage = DownloadService.parse_progress_percentage(percent_str)

                if percentage == 0.0 and d.get("total_bytes"):
                    percentage = round((d["downloaded_bytes"] / d["total_bytes"]) * 100, 1)
                elif percentage == 0.0 and d.get("total_bytes_estimate"):
                    percentage = round(
                        (d["downloaded_bytes"] / d["total_bytes_estimate"]) * 100, 1
                    )

                speed = d.get("_speed_str", "Calculating...").strip()
                eta = d.get("_eta_str", "Unknown").strip()

                asyncio.run_coroutine_threadsafe(
                    QueueService.update_task(
                        task_id,
                        {"progress": percentage, "speed": speed, "eta": eta},
                    ),
                    loop,
                )
            elif d["status"] == "finished":
                logger.info("Download finished for task %s", task_id)

        ffmpeg_available = ConversionService.is_ffmpeg_available()

        ydl_opts = {
            "progress_hooks": [progress_hook],
            "quiet": True,
            "noprogress": True,
            "no_warnings": True,
            "cookiesfrombrowser": (StorageService.get_available_browser(),),
            "source_address": "0.0.0.0",
            "http_headers": {
                "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
            },
            "extractor_args": {
                "youtube": {
                    "player_client": ["android", "ios"]
                }
            }
        }

        if download_type == "audio":
            kbps = "320"
            if "128" in quality:
                kbps = "128"
            elif "192" in quality:
                kbps = "192"
            elif "64" in quality:
                kbps = "64"

            ydl_opts["outtmpl"] = os.path.join(audio_dir, "%(id)s.%(ext)s")

            if format_id:
                ydl_opts["format"] = format_id
            else:
                ydl_opts["format"] = "bestaudio/best"

            if ffmpeg_available:
                ydl_opts["postprocessors"] = [
                    {
                        "key": "FFmpegExtractAudio",
                        "preferredcodec": "mp3",
                        "preferredquality": kbps,
                    }
                ]
            else:
                logger.warning("FFmpeg missing; saving raw audio stream.")
        else:
            ydl_opts["outtmpl"] = os.path.join(video_dir, "%(id)s.%(ext)s")

            if format_id:
                if ffmpeg_available:
                    ydl_opts["format"] = f"{format_id}+bestaudio/best"
                    ydl_opts["merge_output_format"] = "mp4"
                else:
                    ydl_opts["format"] = format_id
            else:
                height = 720
                if "4K" in quality or "2160" in quality:
                    height = 2160
                elif "1440" in quality or "2K" in quality:
                    height = 1440
                elif "1080" in quality:
                    height = 1080
                elif "720" in quality:
                    height = 720
                elif "480" in quality:
                    height = 480
                elif "360" in quality:
                    height = 360
                elif "240" in quality:
                    height = 240
                elif "144" in quality:
                    height = 144

                if ffmpeg_available:
                    ydl_opts["format"] = f"bestvideo[height<={height}]+bestaudio/best/best"
                    ydl_opts["merge_output_format"] = "mp4"
                else:
                    ydl_opts["format"] = f"best[height<={height}][ext=mp4]/best[ext=mp4]/best"
                    logger.warning("FFmpeg missing; using pre-merged stream.")

        def run_ytdl():
            if QueueService.is_cancelled(task_id):
                raise Exception("Download cancelled by user")

            opts = ydl_opts.copy()
            
            # Try without cookies first (cleanest, no warnings)
            opts["cookiesfrombrowser"] = None
            try:
                with yt_dlp.YoutubeDL(opts) as ydl:
                    info = ydl.extract_info(url, download=True)
                    filename = ydl.prepare_filename(info)
            except Exception as e:
                # Check if it fails due to bot protection or login requirement
                err_msg = str(e).lower()
                is_bot_or_restricted = any(x in err_msg for x in ["bot", "confirm", "sign in", "login", "cookie", "members only", "private"])
                if is_bot_or_restricted:
                    logger.warning("Download failed with bot-check or login restriction. Trying browser cookies fallback...")
                    browsers = StorageService.get_available_browsers()
                    last_exception = e
                    filename = None
                    info = None
                    
                    for browser in browsers:
                        opts["cookiesfrombrowser"] = (browser,)
                        try:
                            with yt_dlp.YoutubeDL(opts) as ydl:
                                info = ydl.extract_info(url, download=True)
                                filename = ydl.prepare_filename(info)
                                break
                        except Exception as be:
                            last_exception = be
                            if "cookie" in str(be).lower() or "browser" in str(be).lower() or "permission" in str(be).lower():
                                logger.warning("Failed to download with browser %s cookies: %s", browser, be)
                                continue
                            raise
                    
                    if filename is None or info is None:
                        raise last_exception
                else:
                    raise

            if download_type == "audio" and ffmpeg_available:
                filename = os.path.splitext(filename)[0] + ".mp3"
            elif download_type == "video" and ffmpeg_available:
                filename = os.path.splitext(filename)[0] + ".mp4"

            actual_size = 0
            if os.path.exists(filename):
                actual_size = os.path.getsize(filename)
            else:
                actual_size = info.get("filesize") or info.get("filesize_approx") or 0

            return filename, actual_size

        try:
            filepath, size = await loop.run_in_executor(None, run_ytdl)

            if QueueService.is_cancelled(task_id):
                if os.path.exists(filepath):
                    try:
                        os.remove(filepath)
                    except OSError:
                        pass
                await QueueService.update_task(
                    task_id,
                    {
                        "status": "cancelled",
                        "speed": "0 KB/s",
                        "eta": "00:00",
                    },
                )
                return

            play_url = StorageService.build_play_url(task_id)

            await QueueService.update_task(
                task_id,
                {
                    "status": "completed",
                    "progress": 100.0,
                    "speed": "0 KB/s",
                    "eta": "00:00",
                    "file_path": filepath,
                    "file_size": size,
                    "play_url": play_url,
                },
            )

            await DownloadService.save_to_history(task_id, filepath, size, play_url)

        except Exception as e:
            if QueueService.is_cancelled(task_id) or "cancelled" in str(e).lower():
                await QueueService.update_task(
                    task_id,
                    {
                        "status": "cancelled",
                        "speed": "0 KB/s",
                        "eta": "00:00",
                    },
                )
                return

            logger.exception("Download failed for task %s: %s", task_id, e)
            await QueueService.update_task(
                task_id,
                {
                    "status": "failed",
                    "error": str(e),
                    "progress": 0.0,
                    "speed": "0 KB/s",
                    "eta": "00:00",
                },
            )

    @staticmethod
    async def save_to_history(task_id: str, filepath: str, size: int, play_url: str):
        # Offline single-device mode: no server-side history persistence needed
        pass
