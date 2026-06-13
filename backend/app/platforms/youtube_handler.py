import yt_dlp
import asyncio
from typing import Dict, Any
from app.services.storage_service import StorageService

class YouTubeHandler:
    @staticmethod
    def can_handle(url: str) -> bool:
        return "youtube.com" in url or "youtu.be" in url

    @staticmethod
    async def extract_metadata(url: str) -> Dict[str, Any]:
        loop = asyncio.get_event_loop()
        def _extract():
            browsers = StorageService.get_available_browsers()
            ydl_opts = {
                'skip_download': True,
                'extract_flat': False,
                'quiet': True,
                'no_warnings': True,
                'cookiefile': None,
                'source_address': '0.0.0.0',
                'http_headers': {
                    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36'
                },
                'extractor_args': {
                    'youtube': {
                        'player_client': ['android', 'ios']
                    }
                }
            }
            
            # Try without cookies first (cleanest, no warnings)
            ydl_opts['cookiesfrombrowser'] = None
            try:
                with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                    return ydl.extract_info(url, download=False)
            except Exception as e:
                # Check if it fails due to bot protection or login requirement
                err_msg = str(e).lower()
                is_bot_or_restricted = any(x in err_msg for x in ["bot", "confirm", "sign in", "login", "cookie", "members only", "private"])
                if is_bot_or_restricted:
                    last_exception = e
                    for browser in browsers:
                        ydl_opts['cookiesfrombrowser'] = (browser,)
                        try:
                            with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                                return ydl.extract_info(url, download=False)
                        except Exception as be:
                            last_exception = be
                            if "cookie" in str(be).lower() or "browser" in str(be).lower() or "permission" in str(be).lower():
                                continue
                            raise
                    raise last_exception
                else:
                    raise
        
        try:
            info = await loop.run_in_executor(None, _extract)
            
            # Extract video & audio formats
            formats = []
            if 'formats' in info:
                for f in info['formats']:
                    # Extract useful fields
                    height = f.get('height')
                    ext = f.get('ext')
                    filesize = f.get('filesize') or f.get('filesize_approx') or 0
                    
                    formats.append({
                        'format_id': f.get('format_id'),
                        'ext': ext,
                        'resolution': f"{height}p" if height else (f.get('format_note') or 'audio'),
                        'filesize': filesize,
                        'tbr': f.get('tbr'),
                        'vcodec': f.get('vcodec'),
                        'acodec': f.get('acodec'),
                    })

            return {
                'title': info.get('title', 'Unknown YouTube Video'),
                'thumbnail': info.get('thumbnail', ''),
                'duration': info.get('duration', 0),
                'author': info.get('uploader') or info.get('channel') or 'Unknown Creator',
                'formats': formats,
                'url': url,
                'platform': 'youtube'
            }
        except Exception as e:
            raise Exception(f"YouTube extraction failed: {str(e)}")
