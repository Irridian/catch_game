import os
from pydantic_settings import BaseSettings, SettingsConfigDict
from pydantic import Field

class Settings(BaseSettings):
    # FastAPI Settings
    PROJECT_NAME: str = "CatchAll API"
    API_V1_STR: str = "/api/v1"
    
    # Supabase Settings
    SUPABASE_URL: str = Field(..., validation_alias="SUPABASE_URL")
    SUPABASE_KEY: str = Field(..., validation_alias="SUPABASE_KEY")
    
    # AI Services Keys
    REPLICATE_API_TOKEN: str = Field(..., validation_alias="REPLICATE_API_TOKEN")
    APIKEY_FUN_BASE_URL: str = "https://api.apikey.fun/v1"
    
    # apikey.fun keys per model group
    APIKEY_FUN_KEY_CODEX: str = Field(..., validation_alias="APIKEY_FUN_KEY_codex")
    APIKEY_FUN_KEY_GROK: str = Field(..., validation_alias="APIKEY_FUN_KEY_grok")
    APIKEY_FUN_KEY_CLAUDE: str = Field(..., validation_alias="APIKEY_FUN_KEY_claude")
    
    # Bunny CDN Settings
    BUNNY_CDN_URL: str = Field("https://gamecatch.b-cdn.net", validation_alias="BUNNY_CDN_URL")
    BUNNY_MAP_FILE_PATH: str = Field("/20250120.pmtiles", validation_alias="BUNNY_MAP_FILE_PATH")
    BUNNY_TOKEN_SECURITY_KEY: str = Field("", validation_alias="BUNNY_TOKEN_SECURITY_KEY")
    
    # App Settings
    DEFAULT_AI_MODEL: str = "gpt-4o-mini"  # Можно менять из админки в БД, это дефолт
    
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore"
    )

settings = Settings()
