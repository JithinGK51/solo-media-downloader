import yt_dlp
import asyncio
from typing import Dict, Any

class YouTubeHandler:
    @staticmethod
    def can_handle(url: str) -> bool:
        return "youtube.com" in url or "youtu.be" in url

    @staticmethod
    async def extract_metadata(url: str) -> Dict[str, Any]:
        loop = asyncio.get_event_loop()
        def _extract():
            ydl_opts = {
                'skip_download': True,
                'extract_flat': False,
                'quiet': True,
                'no_warnings': True,
                'cookiefile': None, # Can be added if auth needed
            }
            with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                return ydl.extract_info(url, download=False)
        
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
