import os
import shutil
import asyncio
import logging

logger = logging.getLogger(__name__)

class ConversionService:
    @staticmethod
    def is_ffmpeg_available() -> bool:
        """Checks if FFmpeg is available on the system PATH."""
        return shutil.which("ffmpeg") is not None

    @staticmethod
    async def convert_video_to_audio(input_path: str, output_path: str, format: str = "mp3", bitrate: str = "320k") -> bool:
        """Converts an input video file to a high quality audio file using FFmpeg."""
        if not ConversionService.is_ffmpeg_available():
            logger.warning("FFmpeg is not installed on this system. Audio conversion might fail.")
            # If we don't have FFmpeg, we'll try a fallback rename if the format is compatible
            return False

        # Build FFmpeg command
        # -i: input file, -vn: disable video, -acodec libmp3lame (or other), -ab: bitrate, -y: overwrite
        codec = "libmp3lame" if format == "mp3" else "aac"
        if format == "flac":
            codec = "flac"
            bitrate = None # Lossless doesn't need bitrate

        cmd = [
            "ffmpeg", "-y", "-i", input_path, "-vn",
            "-acodec", codec,
        ]
        if bitrate:
            cmd.extend(["-ab", bitrate])
        cmd.append(output_path)

        try:
            logger.info(f"Running conversion: {' '.join(cmd)}")
            process = await asyncio.create_subprocess_exec(
                *cmd,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.PIPE
            )
            stdout, stderr = await process.communicate()
            
            if process.returncode == 0:
                logger.info("FFmpeg audio conversion completed successfully.")
                return True
            else:
                logger.error(f"FFmpeg error: {stderr.decode()}")
                return False
        except Exception as e:
            logger.exception(f"Exception during FFmpeg conversion: {str(e)}")
            return False
