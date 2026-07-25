from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import Response
import time
import hashlib
import base64

from app.core.config import settings
from app.api.deps import get_current_user
from app.services.pmtiles_extractor import PMTilesExtractor

router = APIRouter()

def sign_bunny_url(url: str, security_key: str, expiration_time: int = 86400) -> str:
    """
    Генерирует URL с токеном Bunny.net Basic Token Authentication (MD5).
    """
    from urllib.parse import urlparse
    parsed = urlparse(url)
    path = parsed.path  # например, "/20250120.pmtiles"
    
    expires = int(time.time()) + expiration_time
    
    # Формат строки для MD5 Token Auth: {security_key}{path}{expires}
    token_str = f"{security_key}{path}{expires}"
    
    # Считаем MD5 хеш бинарно
    hash_obj = hashlib.md5(token_str.encode('utf-8')).digest()
    
    # Base64url кодирование и удаление символов заполнителя (=)
    token = base64.b64encode(hash_obj).decode('utf-8')
    token = token.replace('+', '-').replace('/', '_').replace('=', '')
    
    return f"{url}?token={token}&expires={expires}"

@router.get("/tile-url")
async def get_signed_tile_url():
    """
    Возвращает временную (на 24 часа) подписанную ссылку на карту (.pmtiles в Bunny CDN),
    а также готовый кастомный темный стиль (Style JSON) для рендеринга в MapLibre.
    MapLibre использует PMTiles протокол для точечных Range-запросов к CDN.
    """
    if not settings.BUNNY_TOKEN_SECURITY_KEY:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="BUNNY_TOKEN_SECURITY_KEY is not configured on the server."
        )
        
    base_url = f"{settings.BUNNY_CDN_URL.rstrip('/')}{settings.BUNNY_MAP_FILE_PATH}"
    signed_url = sign_bunny_url(base_url, settings.BUNNY_TOKEN_SECURITY_KEY)
    pmtiles_url = f"pmtiles://{signed_url}"
    
    # Темный стиль для игры — источник указывает напрямую на CDN
    style_json = {
        "version": 8,
        "name": "GameCatch Premium Obsidian & Copper",
        "pitch": 50.0,
        "glyphs": "https://demotiles.maplibre.org/font/{fontstack}/{range}.pbf",
        "sources": {
            "protomaps": {
                "type": "vector",
                "url": pmtiles_url,
                "attribution": "© <a href='https://openstreetmap.org/copyright'>OpenStreetMap</a>"
            }
        },
        "layers": [
            {
                "id": "background",
                "type": "background",
                "paint": {
                    "background-color": "#0A0B0E"
                }
            },
            {
                "id": "earth",
                "type": "fill",
                "source": "protomaps",
                "source-layer": "earth",
                "filter": ["==", "$type", "Polygon"],
                "paint": {
                    "fill-color": "#111217"
                }
            },
            {
                "id": "landuse",
                "type": "fill",
                "source": "protomaps",
                "source-layer": "landuse",
                "paint": {
                    "fill-color": "#15181F"
                }
            },
            {
                "id": "water",
                "type": "fill",
                "source": "protomaps",
                "source-layer": "water",
                "filter": ["==", "$type", "Polygon"],
                "paint": {
                    "fill-color": "#0055FF",
                    "fill-opacity": 0.95
                }
            },
            {
                "id": "water_stream",
                "type": "line",
                "source": "protomaps",
                "source-layer": "water",
                "minzoom": 14,
                "filter": ["in", "kind", "stream"],
                "paint": {
                    "line-color": "#0077FF",
                    "line-width": 1.5
                }
            },
            {
                "id": "water_river",
                "type": "line",
                "source": "protomaps",
                "source-layer": "water",
                "minzoom": 8,
                "filter": ["in", "kind", "river"],
                "paint": {
                    "line-color": "#0077FF",
                    "line-width": [
                        "interpolate", ["exponential", 1.6], ["zoom"],
                        9, 1.0,
                        18, 12.0
                    ]
                }
            },
            {
                "id": "roads_minor",
                "type": "line",
                "source": "protomaps",
                "source-layer": "roads",
                "filter": ["!", ["in", ["get", "class"], ["literal", ["highway", "motorway", "trunk", "primary", "secondary", "tertiary", "major"]]]],
                "paint": {
                    "line-color": "#C87D53",
                    "line-opacity": 0.65,
                    "line-width": [
                        "interpolate", ["exponential", 1.5], ["zoom"],
                        12, 0.6,
                        15, 1.8,
                        18, 4.0
                    ]
                }
            },
            {
                "id": "roads_major_glow",
                "type": "line",
                "source": "protomaps",
                "source-layer": "roads",
                "filter": ["in", ["get", "class"], ["literal", ["highway", "motorway", "trunk", "primary", "secondary", "tertiary", "major"]]],
                "paint": {
                    "line-color": "#00F2FF",
                    "line-opacity": 0.25,
                    "line-width": [
                        "interpolate", ["exponential", 1.5], ["zoom"],
                        10, 2.0,
                        14, 5.5,
                        18, 14.0
                    ]
                }
            },
            {
                "id": "roads_major",
                "type": "line",
                "source": "protomaps",
                "source-layer": "roads",
                "filter": ["in", ["get", "class"], ["literal", ["highway", "motorway", "trunk", "primary", "secondary", "tertiary", "major"]]],
                "paint": {
                    "line-color": "#38BDF8",
                    "line-width": [
                        "interpolate", ["exponential", 1.5], ["zoom"],
                        10, 1.0,
                        14, 2.5,
                        18, 7.0
                    ]
                }
            },
            {
                "id": "buildings_3d",
                "type": "fill-extrusion",
                "source": "protomaps",
                "source-layer": "buildings",
                "paint": {
                    "fill-extrusion-color": "#1F222B",
                    "fill-extrusion-height": [
                        "interpolate", ["linear"], ["zoom"],
                        12, 2,
                        15, ["coalesce", ["get", "height"], ["get", "render_height"], 28]
                    ],
                    "fill-extrusion-base": 0,
                    "fill-extrusion-opacity": 0.88
                }
            },
            {
                "id": "boundaries",
                "type": "line",
                "source": "protomaps",
                "source-layer": "boundaries",
                "paint": {
                    "line-color": "#38BDF8",
                    "line-opacity": 0.3,
                    "line-width": 1.0,
                    "line-dasharray": [2, 4]
                }
            },
            {
                "id": "water_label",
                "type": "symbol",
                "source": "protomaps",
                "source-layer": "water",
                "filter": ["has", "name"],
                "layout": {
                    "text-field": ["get", "name"],
                    "text-size": 11.0
                },
                "paint": {
                    "text-color": "#38BDF8",
                    "text-halo-color": "#0A0B0E",
                    "text-halo-width": 1.5
                }
            },
            {
                "id": "roads_label",
                "type": "symbol",
                "source": "protomaps",
                "source-layer": "roads",
                "minzoom": 13,
                "filter": ["has", "name"],
                "layout": {
                    "symbol-placement": "line",
                    "text-field": ["get", "name"],
                    "text-size": 11.0
                },
                "paint": {
                    "text-color": "#94A3B8",
                    "text-halo-color": "#0A0B0E",
                    "text-halo-width": 1.0
                }
            },
            {
                "id": "places_label",
                "type": "symbol",
                "source": "protomaps",
                "source-layer": "places",
                "filter": ["has", "name"],
                "layout": {
                    "text-field": ["get", "name"],
                    "text-size": [
                        "interpolate", ["linear"], ["zoom"],
                        6, 11,
                        14, 16
                    ]
                },
                "paint": {
                    "text-color": "#F1F5F9",
                    "text-halo-color": "#0A0B0E",
                    "text-halo-width": 2.0
                }
            }
        ]
    }
    
    return {
        "url": signed_url,
        "pmtiles_url": pmtiles_url,
        "style_json": style_json
    }

@router.get("/region")
async def get_map_region(
    lat: float = Query(..., description="Center latitude"),
    lon: float = Query(..., description="Center longitude"),
    radius_km: float = Query(5.0, description="Radius in km"),
    current_user: dict = Depends(get_current_user),
):
    """
    Извлекает региональный PMTiles файл (zoom 0–14, заданный радиус)
    из полного файла на Bunny CDN через HTTP Range-запросы.
    Возвращает готовый .pmtiles файл для кэширования на устройстве.
    """
    if not settings.BUNNY_TOKEN_SECURITY_KEY:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="BUNNY_TOKEN_SECURITY_KEY is not configured."
        )

    base_url = f"{settings.BUNNY_CDN_URL.rstrip('/')}{settings.BUNNY_MAP_FILE_PATH}"
    signed_url = sign_bunny_url(base_url, settings.BUNNY_TOKEN_SECURITY_KEY)

    try:
        extractor = PMTilesExtractor(signed_url)
        region_bytes = extractor.extract_region_bytes(
            lat=lat, lon=lon, radius_km=radius_km
        )
        filename = f"region_{lat:.2f}_{lon:.2f}_{radius_km:.0f}km.pmtiles"
        return Response(
            content=region_bytes,
            media_type="application/octet-stream",
            headers={
                "Content-Disposition": f'attachment; filename="{filename}"'
            }
        )
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to extract map region: {str(e)}"
        )
