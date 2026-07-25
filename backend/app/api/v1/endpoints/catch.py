from fastapi import APIRouter, Depends, HTTPException, status
from typing import Any
import logging
from app.schemas.cards import CatchRequest, CardResponse, AnimalType
from app.api.deps import get_current_user
from app.services.card_creator import CardCreatorService
from app.db.supabase import supabase

logger = logging.getLogger(__name__)
router = APIRouter()

@router.post("/", response_model=CardResponse, status_code=status.HTTP_201_CREATED)
async def catch_animal(
    request: CatchRequest,
    current_user: dict = Depends(get_current_user)
) -> Any:
    """
    Эндпоинт для поимки существа:
    1. Проверяет наличие доступных приманок у пользователя (Мясные для Cat/Dog, Зерновые для Bird).
    2. Списывает 1 приманку.
    3. Вырезает фон, генерирует карточку на 5 языках и логирует расходы.
    """
    user_id = current_user["id"]
    
    if user_id == "00000000-0000-0000-0000-000000000000":
        profile = {
            "id": user_id,
            "meat_lures": 3,
            "grain_lures": 1,
            "user_tier": "base"
        }
    else:
        # Recharge lures first
        try:
            supabase.rpc("recharge_user_lures", {"p_user_id": user_id}).execute()
        except Exception as e:
            logger.error(f"Error calling recharge_user_lures RPC: {e}")
            
        # 1. Получаем профиль пользователя для проверки приманок
        profile_response = supabase.table("profiles").select("*").eq("id", user_id).single().execute()
        if not profile_response.data:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User profile not found"
            )
        profile = profile_response.data
    
    # Определяем нужный тип приманки
    lure_field = "meat_lures" if request.animal_type in (AnimalType.CAT, AnimalType.DOG) else "grain_lures"
    available_lures = profile.get(lure_field, 0)
    
    if available_lures <= 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"No available lures of type: {lure_field}. Please wait for recharge."
        )
        
    # 2. Списываем приманку и обновляем время последнего использования
    if user_id != "00000000-0000-0000-0000-000000000000":
        supabase.table("profiles").update({
            lure_field: available_lures - 1,
            "last_lure_use_time": "now()"
        }).eq("id", user_id).execute()
    
    # 3. Запускаем оркестратор создания карточки
    try:
        card = await CardCreatorService.create_card(request, user_id)
        return card
    except Exception as e:
        # Восстанавливаем списанную приманку в случае системного сбоя обработки
        if user_id != "00000000-0000-0000-0000-000000000000":
            supabase.table("profiles").update({
                lure_field: available_lures
            }).eq("id", user_id).execute()
        
        logger.error(f"Error during card creation: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to create card: {str(e)}"
        )
