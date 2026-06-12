import yt_dlp
import asyncio
from typing import Dict, Any

class DirectHandler:
    @staticmethod
    def can_handle(url: str) -> bool:
        # Fallback handler, matches any valid URL format
        return url.startswith("http://") or url.startswith("https://")

    @staticmethod
    async def extract_metadata(url: str) -> Dict[str, Any]:
        loop = asyncio.get_event_loop()
        def _extract():
            ydl_opts = {
                'skip_download': True,
                'extract_flat': False,
                'quiet': True,
                'no_warnings': True,
            }
            with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                return ydl.extract_info(url, download=False)
        
        try:
            info = await loop.run_in_executor(None, _extract)
            
            formats = []
            if 'formats' in info:
                for f in info['formats']:
                    height = f.get('height')
                    ext = f.get('ext')
                    filesize = f.get('filesize') or f.get('filesize_approx') or 0
                    
                    formats.append({
                        'format_id': f.get('format_id'),
                        'ext': ext,
                        'resolution': f"{height}p" if height else (f.get('format_note') or 'standard'),
                        'filesize': filesize,
                        'vcodec': f.get('vcodec'),
                        'acodec': f.get('acodec'),
                    })

            return {
                'title': info.get('title') or 'Direct Stream Link',
                'thumbnail': info.get('thumbnail', ''),
                'duration': info.get('duration', 0),
                'author': info.get('uploader') or 'Direct Server',
                'formats': formats,
                'url': url,
                'platform': info.get('extractor_key', 'direct').lower()
            }
        except Exception as e:
            raise Exception(f"Direct stream extraction failed: {str(e)}")
