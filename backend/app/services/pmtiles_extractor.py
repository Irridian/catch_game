"""
PMTiles Region Extractor Service

Извлекает тайлы для региона (bbox/radius) из удалённого PMTiles файла на Bunny CDN
через HTTP Range-запросы и формирует в памяти компактный PMTiles файл (~10-15 МБ).

Не сохраняет файлы на сервере — сразу отдаёт байты/поток клиенту.
"""
import io
import math
import logging
import requests
from typing import Tuple, List
from concurrent.futures import ThreadPoolExecutor, as_completed

from pmtiles.reader import Reader
from pmtiles.writer import Writer
from pmtiles.tile import zxy_to_tileid

logger = logging.getLogger(__name__)

def lon_to_tile_x(lon: float, zoom: int) -> int:
    """Convert longitude to tile X coordinate."""
    return int(math.floor((lon + 180.0) / 360.0 * (1 << zoom)))

def lat_to_tile_y(lat: float, zoom: int) -> int:
    """Convert latitude to tile Y coordinate (TMS -> slippy map)."""
    lat_rad = math.radians(lat)
    n = 1 << zoom
    return int(math.floor((1.0 - math.log(math.tan(lat_rad) + 1.0 / math.cos(lat_rad)) / math.pi) / 2.0 * n))

def get_tiles_for_bbox(
    min_lon: float, min_lat: float, max_lon: float, max_lat: float,
    min_zoom: int = 0, max_zoom: int = 14
) -> List[Tuple[int, int, int]]:
    """Compute all (z, x, y) tiles covering the bounding box."""
    tiles = []
    for z in range(min_zoom, max_zoom + 1):
        x_min = max(0, lon_to_tile_x(min_lon, z))
        x_max = min((1 << z) - 1, lon_to_tile_x(max_lon, z))
        y_min = max(0, lat_to_tile_y(max_lat, z))
        y_max = min((1 << z) - 1, lat_to_tile_y(min_lat, z))
        
        for x in range(x_min, x_max + 1):
            for y in range(y_min, y_max + 1):
                tiles.append((z, x, y))
    return tiles

def bbox_from_center(lat: float, lon: float, radius_km: float = 5.0) -> Tuple[float, float, float, float]:
    """
    Compute bounding box from center point and radius in km.
    Returns (min_lon, min_lat, max_lon, max_lat).
    """
    d_lat = radius_km / 111.0
    d_lon = radius_km / (111.0 * math.cos(math.radians(lat)))
    return (
        lon - d_lon,
        lat - d_lat,
        lon + d_lon,
        lat + d_lat,
    )

class HttpSource:
    """Thread-safe HTTP Range Source for PMTiles Reader."""
    def __init__(self, url: str):
        self.url = url
        self.session = requests.Session()
        adapter = requests.adapters.HTTPAdapter(pool_connections=20, pool_maxsize=20)
        self.session.mount("https://", adapter)
        self.session.mount("http://", adapter)
    
    def get(self, offset: int, length: int) -> bytes:
        headers = {"Range": f"bytes={offset}-{offset + length - 1}"}
        resp = self.session.get(self.url, headers=headers, timeout=30)
        if resp.status_code not in (200, 206):
            raise Exception(f"HTTP Range request failed: {resp.status_code}")
        return resp.content

class PMTilesExtractor:
    """
    Service to extract regional PMTiles on-the-fly without server disk retention.
    """
    def __init__(self, source_url: str):
        self.source_url = source_url
        self.source = HttpSource(source_url)
        self.reader = Reader(self.source.get)
        self.header = self.reader.header()

    def extract_region_bytes(
        self, lat: float, lon: float, radius_km: float = 5.0, min_zoom: int = 0, max_zoom: int = 14
    ) -> bytes:
        min_lon, min_lat, max_lon, max_lat = bbox_from_center(lat, lon, radius_km)
        target_tiles = get_tiles_for_bbox(min_lon, min_lat, max_lon, max_lat, min_zoom, max_zoom)
        
        logger.info(f"[PMTilesExtractor] Extracting region for lat={lat}, lon={lon}, radius={radius_km}km ({len(target_tiles)} tiles)")
        
        def fetch_tile(t_tuple):
            z, x, y = t_tuple
            tile_id = zxy_to_tileid(z, x, y)
            try:
                data = self.reader.get(z, x, y)
                if data:
                    return (tile_id, data)
            except Exception as e:
                logger.warning(f"[PMTilesExtractor] Error fetching tile z={z}/x={x}/y={y}: {e}")
            return None

        tiles_to_write = []
        with ThreadPoolExecutor(max_workers=16) as executor:
            futures = [executor.submit(fetch_tile, t) for t in target_tiles]
            for f in as_completed(futures):
                res = f.result()
                if res:
                    tiles_to_write.append(res)
        
        # Sort tiles by tile_id before writing (PMTiles requirement)
        tiles_to_write.sort(key=lambda item: item[0])
        
        out_buf = io.BytesIO()
        writer = Writer(out_buf)
        for tile_id, data in tiles_to_write:
            writer.write_tile(tile_id, data)
        
        metadata = self.reader.metadata() or {}
        writer.finalize(
            {
                "tile_type": self.header["tile_type"],
                "tile_compression": self.header["tile_compression"],
                "min_zoom": min_zoom,
                "max_zoom": max_zoom,
                "min_lon_e7": int(min_lon * 10000000),
                "min_lat_e7": int(min_lat * 10000000),
                "max_lon_e7": int(max_lon * 10000000),
                "max_lat_e7": int(max_lat * 10000000),
                "center_lon_e7": int(lon * 10000000),
                "center_lat_e7": int(lat * 10000000),
                "center_zoom": 12,
            },
            metadata
        )
        
        result_bytes = out_buf.getvalue()
        logger.info(f"[PMTilesExtractor] Generated regional PMTiles size: {len(result_bytes)} bytes ({len(result_bytes) / 1024 / 1024:.2f} MB)")
        return result_bytes
