import httpx
import json
import logging
from typing import Dict, Any, Optional
from app.core.config import settings
from app.db.supabase import supabase

logger = logging.getLogger(__name__)

# Тарифы моделей за 1,000,000 токенов (в USD)
MODEL_PRICING = {
    "gpt-4o-mini": {"input": 0.15, "output": 0.60},
    "claude-3-haiku": {"input": 0.25, "output": 1.25},
    "grok-beta": {"input": 2.00, "output": 10.00},
}

class AIGeneratorError(Exception):
    """Исключение для ошибок генерации контента."""
    pass

class AIGeneratorService:
    @staticmethod
    def calculate_cost(model_name: str, input_tokens: int, output_tokens: int) -> float:
        """
        Рассчитывает стоимость запроса на основе тарифов за 1M токенов.
        """
        pricing = MODEL_PRICING.get(model_name, MODEL_PRICING["gpt-4o-mini"])
        input_cost = (input_tokens / 1_000_000) * pricing["input"]
        output_cost = (output_tokens / 1_000_000) * pricing["output"]
        return round(input_cost + output_cost, 6)

    @classmethod
    async def generate_card_data(
        cls, 
        animal_type: str, 
        image_url: str, 
        user_id: Optional[str] = None,
        model_name: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        Отправляет фото животного в apikey.fun (Vision LLM) для генерации 
        характеристик и переводов на 5 языках за один раз.
        """
        active_model = model_name or settings.DEFAULT_AI_MODEL
        url = f"{settings.APIKEY_FUN_BASE_URL}/chat/completions"
        
        # Динамический выбор API-ключа в зависимости от группы модели
        api_key = settings.APIKEY_FUN_KEY_CODEX
        model_lower = active_model.lower()
        if "grok" in model_lower:
            api_key = settings.APIKEY_FUN_KEY_GROK
        elif "claude" in model_lower or "haiku" in model_lower:
            api_key = settings.APIKEY_FUN_KEY_CLAUDE
            
        headers = {
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json"
        }
        
        # Промпт, требующий строгую JSON-структуру на 5 языках
        system_prompt = (
            "You are a wildlife researcher generating trading cards for animals spotted in a city. "
            "Analyze the provided image (which contains a {animal_type}). "
            "Generate stats (Charm, Speed, Might - integers from 1 to 100) and unique character name and funny description. "
            "You MUST output a single valid JSON object containing localized fields for 5 languages: "
            "English ('en'), Russian ('ru'), French ('fr'), German ('de'), Spanish ('es').\n\n"
            "Format the JSON exactly like this:\n"
            "{\n"
            "  \"stats\": {\"charm\": 85, \"speed\": 40, \"might\": 50},\n"
            "  \"translations\": {\n"
            "    \"en\": {\"name\": \"Baron Peach\", \"description\": \"A cute peach-colored cat that reigns over the local trash bins.\", \"traits\": [\"Friendly\", \"Fluffy\"]},\n"
            "    \"ru\": {\"name\": \"Барон Персик\", \"description\": \"Милый персиковый кот, правящий местными мусорными баками.\", \"traits\": [\"Дружелюбный\", \"Пушистый\"]},\n"
            "    \"fr\": {\"name\": \"Baron Pêche\", \"description\": \"Un chat mignon de couleur pêche qui règne sur les poubelles locales.\", \"traits\": [\"Amical\", \"Doux\"]},\n"
            "    \"de\": {\"name\": \"Baron Pfirsich\", \"description\": \"Eine süße pfirsichfarbene Katze, die über die Mülltonnen herrscht.\", \"traits\": [\"Freundlich\", \"Flauschig\"]},\n"
            "    \"es\": {\"name\": \"Barón Melocotón\", \"description\": \"Un lindo gato color melocotón que reina en los basureros locales.\", \"traits\": [\"Amigable\", \"Peludo\"]}\n"
            "  }\n"
            "}"
        ).replace("{animal_type}", animal_type)

        payload = {
            "model": active_model,
            "response_format": {"type": "json_object"},
            "messages": [
                {
                    "role": "system",
                    "content": system_prompt
                },
                {
                    "role": "user",
                    "content": [
                        {
                            "type": "text", 
                            "text": f"Analyze this spotted {animal_type} and generate the JSON card data."
                        },
                        {
                            "type": "image_url",
                            "image_url": {
                                "url": image_url
                            }
                        }
                    ]
                }
            ],
            "max_tokens": 1000
        }

        async with httpx.AsyncClient(timeout=45.0) as client:
            try:
                response = await client.post(url, headers=headers, json=payload)
                if response.status_code != 200:
                    logger.error(f"Failed to call apikey.fun: {response.text}")
                    raise AIGeneratorError(f"AI generation service error: {response.status_code}")
                
                res_data = response.json()
                content = res_data["choices"][0]["message"]["content"]
                
                # Парсим лог токенов
                usage = res_data.get("usage", {})
                input_tokens = usage.get("prompt_tokens", 0)
                output_tokens = usage.get("completion_tokens", 0)
                
                # Считаем косты
                cost = cls.calculate_cost(active_model, input_tokens, output_tokens)
                
                # Логируем расходы в Supabase
                try:
                    supabase.table("ai_usage_logs").insert({
                        "user_id": user_id,
                        "model_name": active_model,
                        "tokens_input": input_tokens,
                        "tokens_output": output_tokens,
                        "cost_usd": cost
                    }).execute()
                except Exception as db_err:
                    # Ошибка логов не должна ломать игровой процесс, просто пишем в лог
                    logger.warning(f"Failed to write AI usage log to DB: {str(db_err)}")

                return json.loads(content)
                
            except json.JSONDecodeError as parse_err:
                logger.error(f"Failed to parse JSON response from AI: {str(parse_err)}")
                raise AIGeneratorError("AI returned invalid JSON structure")
            except httpx.HTTPError as net_err:
                logger.error(f"Network error calling apikey.fun API: {str(net_err)}")
                raise AIGeneratorError("AI service unreachable")
