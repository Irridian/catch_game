from pydantic import BaseModel, Field, HttpUrl
from typing import Dict, List, Optional
from enum import Enum

class AnimalType(str, Enum):
    CAT = "cat"
    DOG = "dog"
    BIRD = "bird"

class RarityType(str, Enum):
    FOUNDLING = "foundling"
    STRAY = "stray"
    EXPLORER = "explorer"
    ARISTOCRAT = "aristocrat"
    PHANTOM = "phantom"

class TranslationSchema(BaseModel):
    name: str = Field(..., description="Localized name of the animal")
    description: str = Field(..., description="Localized funny description")
    traits: List[str] = Field(default=[], description="List of localized traits/tags")

class StatsSchema(BaseModel):
    charm: int = Field(..., ge=1, le=100)
    speed: int = Field(..., ge=1, le=100)
    might: int = Field(..., ge=1, le=100)

class CatchRequest(BaseModel):
    animal_type: AnimalType
    original_photo_url: str = Field(..., description="URL of the original photo stored in Supabase Storage")
    latitude: Optional[float] = Field(None, ge=-90.0, le=90.0)
    longitude: Optional[float] = Field(None, ge=-180.0, le=180.0)
    bonus_chance: float = Field(0.0, description="Bonus chance from the mini-game scale accuracy (0.05 for green, 0.01 for yellow, 0.0 for orange)")

class CardResponse(BaseModel):
    id: str
    animal_type: AnimalType
    rarity: RarityType
    original_photo_url: str
    cutout_photo_url: str
    latitude: Optional[float]
    longitude: Optional[float]
    stats: StatsSchema
    translations: Dict[str, TranslationSchema] = Field(..., description="Dictionary with language keys ('en', 'ru', 'fr', 'de', 'es') and translations")
