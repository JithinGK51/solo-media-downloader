from app.platforms import get_handler_for_url
from typing import Dict, Any

class MetadataService:
    @staticmethod
    async def get_metadata(url: str) -> Dict[str, Any]:
        handler = get_handler_for_url(url)
        if not handler:
            raise Exception("No extractor handler found for the provided URL.")
        return await handler.extract_metadata(url)
