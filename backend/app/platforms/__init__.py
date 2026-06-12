from .youtube_handler import YouTubeHandler
from .instagram_handler import InstagramHandler
from .facebook_handler import FacebookHandler
from .tiktok_handler import TikTokHandler
from .direct_handler import DirectHandler

# Ordered by specificity (DirectHandler last as it matches any http/s URL)
HANDLERS = [
    YouTubeHandler,
    InstagramHandler,
    FacebookHandler,
    TikTokHandler,
    DirectHandler,
]

def get_handler_for_url(url: str):
    for handler in HANDLERS:
        if handler.can_handle(url):
            return handler
    return None
