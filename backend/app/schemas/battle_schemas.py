from enum import Enum
from typing import List, Optional
from pydantic import BaseModel, Field


class BodyZone(str, Enum):
    HEAD = "HEAD"
    CHEST = "CHEST"
    FRONT_PAWS = "FRONT_PAWS"
    BACK_PAWS = "BACK_PAWS"
    TAIL = "TAIL"


class PetStats(BaseModel):
    hp: int = Field(gt=0, description="Max HP")
    current_hp: int = Field(ge=0, description="Current HP")
    might: int = Field(ge=1, description="Might stat")
    speed: int = Field(ge=1, description="Speed stat")
    charm: int = Field(ge=1, description="Charm stat")
    bird_stat_bonus: Optional[str] = Field(default=None, description="Stat boosted by bird: MIGHT, SPEED, CHARM")
    bird_bonus_pct: float = Field(default=0.0, description="Bonus multiplier e.g. 0.15 for +15%")


class TurnChoice(BaseModel):
    attack_zone: BodyZone
    block_zones: List[BodyZone] = Field(min_items=2, max_items=2)


class RoundOutcome(str, Enum):
    HIT = "HIT"
    BLOCKED = "BLOCKED"
    DODGED = "DODGED"
    CRITICAL_HIT = "CRITICAL_HIT"
    FEINT = "FEINT"


class SingleAttackResult(BaseModel):
    attacker_id: str
    defender_id: str
    attack_zone: BodyZone
    outcome: RoundOutcome
    damage_dealt: int
    is_blocked: bool
    is_crit: bool
    is_dodge: bool
    is_feint: bool
    log_text: str


class RoundResult(BaseModel):
    round_number: int
    pet_a_attack: SingleAttackResult
    pet_b_attack: SingleAttackResult
    pet_a_current_hp: int
    pet_b_current_hp: int
    is_battle_over: bool
    winner_id: Optional[str] = None


class BattleStartRequest(BaseModel):
    player_pet_id: str
    opponent_pet_id: str
    player_stats: PetStats
    opponent_stats: PetStats


class BattleSessionState(BaseModel):
    session_id: str
    player_pet_id: str
    opponent_pet_id: str
    player_stats: PetStats
    opponent_stats: PetStats
    current_round: int = 1
    is_over: bool = False
    winner_id: Optional[str] = None
    history: List[RoundResult] = []
