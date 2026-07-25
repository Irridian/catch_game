from fastapi import APIRouter
from app.api.v1.endpoints import catch, map, battle

api_router = APIRouter()

api_router.include_router(catch.router, prefix="/catch", tags=["catch"])
api_router.include_router(map.router, prefix="/map", tags=["map"])
api_router.include_router(battle.router, prefix="/battle", tags=["battle"])

