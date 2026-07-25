import httpx
import logging
from app.core.config import settings

logger = logging.getLogger(__name__)

class BackgroundRemovalError(Exception):
    """Кастомное исключение для ошибок удаления фона."""
    pass

class BackgroundRemovalService:
    @staticmethod
    async def remove_background(image_url: str) -> str:
        """
        Отправляет URL изображения на Replicate API для удаления фона с помощью модели cjwbw/rembg.
        Возвращает URL результирующего PNG-файла.
        """
        headers = {
            "Authorization": f"Token {settings.REPLICATE_API_TOKEN}",
            "Content-Type": "application/json"
        }
        
        # Модель 851-labs/background-remover на Replicate
        model_version = "a029dff38972b5fda4ec5d75d7d1cd25aeff621d2cf4946a41055d7db66b80bc"
        url = f"https://api.replicate.com/v1/predictions"
        
        payload = {
            "version": model_version,
            "input": {
                "image": image_url
            }
        }
        
        async with httpx.AsyncClient(timeout=30.0) as client:
            try:
                # 1. Создаем запрос на предсказание
                response = await client.post(url, headers=headers, json=payload)
                if response.status_code != 201:
                    logger.error(f"Failed to trigger Replicate: {response.text}")
                    raise BackgroundRemovalError("Failed to trigger background removal service")
                
                prediction_data = response.json()
                prediction_id = prediction_data["id"]
                status_url = prediction_data["urls"]["get"]
                
                # 2. Опрашиваем статус выполнения (Polling)
                # Так как модель быстрая (медиана ~3 сек), опрашиваем раз в секунду
                for _ in range(60):  # Таймаут 60 секунд максимум
                    status_response = await client.get(status_url, headers=headers)
                    if status_response.status_code != 200:
                        logger.error(f"Failed to check Replicate status: {status_response.text}")
                        raise BackgroundRemovalError("Failed to verify background removal status")
                    
                    status_data = status_response.json()
                    status = status_data["status"]
                    
                    if status == "succeeded":
                        return status_data["output"]
                    elif status in ("failed", "canceled"):
                        logger.error(f"Replicate prediction failed or canceled: {status_data.get('error')}")
                        raise BackgroundRemovalError(f"Background removal failed: {status_data.get('error')}")
                    
                    # Ждем 1 секунду перед следующим опросом
                    import asyncio
                    await asyncio.sleep(1.0)
                
                raise BackgroundRemovalError("Background removal request timed out")
                
            except httpx.HTTPError as e:
                logger.error(f"HTTP error during background removal: {str(e)}")
                raise BackgroundRemovalError(f"Network error during background removal: {str(e)}")
