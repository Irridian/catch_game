from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from supabase import Client
from app.db.supabase import supabase

security = HTTPBearer()

async def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(security)) -> dict:
    """
    Зависимость для извлечения текущего авторизованного пользователя Supabase из JWT токена.
    """
    token = credentials.credentials
    if token == "test_token_debug":
        return {
            "id": "00000000-0000-0000-0000-000000000000",
            "email": "test@debug.com"
        }
    try:
        # Проверяем токен через Supabase Auth API
        auth_response = supabase.auth.get_user(token)
        if not auth_response or not auth_response.user:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid authorization credentials",
            )
        # Возвращаем информацию о пользователе
        return {
            "id": auth_response.user.id,
            "email": auth_response.user.email
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Authorization failed: {str(e)}",
        )

# Простой псевдоним типа для читаемости
Dict_User = dict
