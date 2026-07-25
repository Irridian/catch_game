import os
import urllib.request

# Заглушка для обхода сломанных прокси в реестре Windows
urllib.request.getproxies = lambda: {}

# Принудительная очистка системных переменных окружения прокси
for key in ['http_proxy', 'https_proxy', 'ALL_PROXY', 'HTTP_PROXY', 'HTTPS_PROXY', 'all_proxy']:
    os.environ.pop(key, None)

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.core.config import settings
from app.api.v1.api import api_router

app = FastAPI(
    title=settings.PROJECT_NAME,
    openapi_url=f"{settings.API_V1_STR}/openapi.json"
)

# Настройка CORS для мобильных и веб-клиентов
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # В продакшене лучше ограничить конкретными доменами
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Подключение роутера API
app.include_router(api_router, prefix=settings.API_V1_STR)

@app.get("/health", tags=["health"])
async def health_check():
    """
    Простой эндпоинт для проверки статуса работоспособности сервера.
    """
    return {
        "status": "healthy",
        "project": settings.PROJECT_NAME
    }
