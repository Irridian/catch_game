import random
import logging
from typing import Dict, Any, Tuple
from app.schemas.cards import CatchRequest, RarityType
from app.services.background_removal import BackgroundRemovalService
from app.services.ai_generator import AIGeneratorService
from app.db.supabase import supabase

logger = logging.getLogger(__name__)

class CardCreatorService:
    @staticmethod
    def roll_rarity(bonus_chance: float) -> RarityType:
        """
        Рассчитывает редкость существа случайным образом с учетом бонуса за точность шкалы.
        Базовые шансы:
        - Foundling (Common): 60%
        - Stray (Uncommon): 25%
        - Explorer (Rare): 10%
        - Aristocrat (Epic): 4%
        - Phantom (Legendary): 1%
        """
        # Сдвиг шансов
        phantom_chance = 0.01 + bonus_chance
        aristocrat_chance = 0.04 + (bonus_chance * 0.5)
        explorer_chance = 0.10
        stray_chance = 0.25
        
        roll = random.random()
        
        if roll < phantom_chance:
            return RarityType.PHANTOM
        elif roll < (phantom_chance + aristocrat_chance):
            return RarityType.ARISTOCRAT
        elif roll < (phantom_chance + aristocrat_chance + explorer_chance):
            return RarityType.EXPLORER
        elif roll < (phantom_chance + aristocrat_chance + explorer_chance + stray_chance):
            return RarityType.STRAY
        else:
            return RarityType.FOUNDLING

    @staticmethod
    async def upload_cutout_to_supabase(cutout_url: str) -> str:
        """
        Скачивает изображение с Replicate и загружает его в наш Supabase Storage,
        чтобы ссылка не протухла со временем.
        """
        import httpx
        try:
            async with httpx.AsyncClient() as client:
                response = await client.get(cutout_url)
                if response.status_code != 200:
                    logger.error(f"Failed to download cutout from Replicate: {response.text}")
                    return cutout_url
                
                bytes_data = response.content
                
            import uuid
            filename = f"cutout_{uuid.uuid4().hex}.png"
            storage_path = f"cutouts/{filename}"
            
            # Загружаем в ведро animal-photos
            supabase.storage.from_("animal-photos").upload(
                path=storage_path,
                file=bytes_data,
                file_options={"content-type": "image/png"}
            )
            public_url = supabase.storage.from_("animal-photos").get_public_url(storage_path)
            return public_url
        except Exception as e:
            logger.error(f"Failed to upload cutout to Supabase Storage: {e}")
            return cutout_url

    @staticmethod
    def extract_storage_path(url: str) -> str:
        """
        Извлекает относительный путь файла в бакете из его публичного URL.
        Пример: https://.../storage/v1/object/public/animal-photos/photos/catch_123.jpg -> photos/catch_123.jpg
        """
        marker = "/public/animal-photos/"
        if marker in url:
            return url.split(marker)[1]
        return ""

    @classmethod
    async def create_card(cls, request: CatchRequest, user_id: str) -> Dict[str, Any]:
        """
        Полный оркестратор создания карточки:
        1. Рассчитывает редкость.
        2. Удаляет фон.
        3. Генерирует AI характеристики и тексты на 5 языках.
        4. Записывает транзакцию в БД.
        """
        import time
        start_time = time.time()

        # 1. Рассчитываем редкость
        rarity = cls.roll_rarity(request.bonus_chance)
        
        # 2. Запускаем удаление фона
        logger.info(f"Removing background for image: {request.original_photo_url}")
        bg_start = time.time()
        try:
            cutout_url = await BackgroundRemovalService.remove_background(request.original_photo_url)
            logger.info(f"[TIMING] Background removal took {time.time() - bg_start:.2f} seconds")
        except Exception as bg_err:
            logger.error(f"[TIMING] Background removal failed after {time.time() - bg_start:.2f} seconds: {bg_err}")
            raise bg_err
        
        # Скачиваем вырезанный силуэт с Replicate и переносим в наш Supabase Storage
        upload_start = time.time()
        try:
            cutout_url = await cls.upload_cutout_to_supabase(cutout_url)
            logger.info(f"[TIMING] Cutout upload took {time.time() - upload_start:.2f} seconds")
        except Exception as upload_err:
            logger.error(f"[TIMING] Cutout upload failed after {time.time() - upload_start:.2f} seconds: {upload_err}")
        
        # Удаляем оригинальный временный снимок, чтобы не забивать хранилище
        if request.original_photo_url:
            try:
                orig_path = cls.extract_storage_path(request.original_photo_url)
                if orig_path:
                    supabase.storage.from_("animal-photos").remove([orig_path])
                    logger.info(f"Successfully deleted temporary original photo: {orig_path}")
            except Exception as e:
                logger.error(f"Failed to delete temporary original photo: {e}")
        
        # 3. Генерируем AI контент (Gemini / Claude / GPT через apikey.fun)
        logger.info(f"Generating card content for {request.animal_type}")
        ai_start = time.time()
        try:
            ai_data = await AIGeneratorService.generate_card_data(
                animal_type=request.animal_type.value,
                image_url=cutout_url,
                user_id=user_id
            )
            logger.info(f"[TIMING] LLM Generation took {time.time() - ai_start:.2f} seconds")
        except Exception as ai_err:
            logger.error(f"[TIMING] LLM Generation failed after {time.time() - ai_start:.2f} seconds: {ai_err}")
            raise ai_err
            
        # Calculate stats / buff_value based on animal_type and rarity
        animal_type_str = request.animal_type.value
        rarity_str = rarity.value

        # Rarity stat ranges for Cats & Dogs
        stat_ranges = {
            "foundling": (1, 10),
            "stray": (11, 20),
            "explorer": (21, 30),
            "aristocrat": (31, 40),
            "phantom": (41, 50),
        }
        # Rarity buff_value ranges for Birds
        bird_buff_ranges = {
            "foundling": (1, 3),
            "stray": (3, 6),
            "explorer": (6, 9),
            "aristocrat": (9, 12),
            "phantom": (12, 15),
        }

        db_might = None
        db_speed = None
        db_charm = None
        db_walk_buff_value = None

        if animal_type_str in ["cat", "dog"]:
            low, high = stat_ranges.get(rarity_str, (1, 10))
            db_might = random.randint(low, high)
            db_speed = random.randint(low, high)
            db_charm = random.randint(low, high)
            ai_data["stats"] = {"might": db_might, "speed": db_speed, "charm": db_charm}
        elif animal_type_str == "bird":
            low, high = bird_buff_ranges.get(rarity_str, (1, 3))
            db_walk_buff_value = random.randint(low, high)
            ai_data["stats"] = {"might": 0, "speed": 0, "charm": 0, "buff_value": db_walk_buff_value}

        logger.info(f"[TIMING] Total create_card execution took {time.time() - start_time:.2f} seconds")
        
        # 4. Сохраняем в Supabase БД (пропускаем для тестового пользователя)
        if user_id == "00000000-0000-0000-0000-000000000000":
            animal_id = "999999"
        else:
            # Если это птица, удаляем предыдущую птицу этого игрока (у игрока может быть не более одной птицы)
            if animal_type_str == "bird":
                try:
                    logger.info(f"User {user_id} caught a new bird. Deleting older bird companion...")
                    res = supabase.table("caught_animals").delete().eq("user_id", user_id).eq("animal_type", "bird").execute()
                    logger.info(f"Deleted older bird companion: {res.data if hasattr(res, 'data') else res}")
                except Exception as del_err:
                    logger.error(f"Failed to delete previous bird companion: {del_err}")

            insert_data = {
                "user_id": user_id,
                "animal_type": animal_type_str,
                "rarity": rarity_str,
                "original_photo_url": request.original_photo_url,
                "cutout_photo_url": cutout_url,
                "latitude": request.latitude,
                "longitude": request.longitude,
            }
            if db_might is not None:
                insert_data["might"] = db_might
                insert_data["speed"] = db_speed
                insert_data["charm"] = db_charm
            if db_walk_buff_value is not None:
                insert_data["walk_buff_value"] = db_walk_buff_value

            # Запись в caught_animals
            animal_insert = supabase.table("caught_animals").insert(insert_data).execute()
            
            animal_record = animal_insert.data[0]
            animal_id = animal_record["id"]
            
            # Запись переводов в caught_animal_translations
            translations_to_insert = []
            for lang_code, trans in ai_data["translations"].items():
                translations_to_insert.append({
                    "animal_id": animal_id,
                    "language_code": lang_code,
                    "name": trans["name"],
                    "description": trans["description"],
                    "personality_traits": json_data_format(trans.get("traits", []))
                })
                
            supabase.table("caught_animal_translations").insert(translations_to_insert).execute()
        
        # Возвращаем готовую карточку
        return {
            "id": animal_id,
            "animal_type": request.animal_type,
            "rarity": rarity,
            "original_photo_url": request.original_photo_url,
            "cutout_photo_url": cutout_url,
            "latitude": request.latitude,
            "longitude": request.longitude,
            "stats": ai_data["stats"],
            "translations": ai_data["translations"]
        }

def json_data_format(traits: list) -> dict:
    # Обертка для соответствия jsonb в Supabase
    return {"traits": traits}
