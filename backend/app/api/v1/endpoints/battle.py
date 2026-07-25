import uuid
from typing import Dict
from fastapi import APIRouter, HTTPException
from app.schemas.battle_schemas import (
    BattleStartRequest,
    BattleSessionState,
    TurnChoice,
    RoundResult,
)
from app.services.battle_engine import execute_round, generate_ai_choice

router = APIRouter()

# In-memory storage for active battle sessions (in production: Redis/DB)
active_sessions: Dict[str, BattleSessionState] = {}


@router.post("/start", response_model=BattleSessionState)
def start_battle(req: BattleStartRequest):
    session_id = str(uuid.uuid4())
    session = BattleSessionState(
        session_id=session_id,
        player_pet_id=req.player_pet_id,
        opponent_pet_id=req.opponent_pet_id,
        player_stats=req.player_stats,
        opponent_stats=req.opponent_stats,
    )
    active_sessions[session_id] = session
    return session


@router.get("/state/{session_id}", response_model=BattleSessionState)
def get_battle_state(session_id: str):
    if session_id not in active_sessions:
        raise HTTPException(status_code=404, detail="Battle session not found")
    return active_sessions[session_id]


@router.post("/turn/{session_id}", response_model=RoundResult)
def submit_turn(session_id: str, player_choice: TurnChoice):
    if session_id not in active_sessions:
        raise HTTPException(status_code=404, detail="Battle session not found")

    session = active_sessions[session_id]
    if session.is_over:
        raise HTTPException(status_code=400, detail="Battle is already finished")

    # Generate AI choice for opponent
    ai_choice = generate_ai_choice(session.opponent_stats, session.history)

    # Execute round
    round_result = execute_round(
        round_number=session.current_round,
        pet_a_id=session.player_pet_id,
        pet_b_id=session.opponent_pet_id,
        pet_a_stats=session.player_stats,
        pet_b_stats=session.opponent_stats,
        choice_a=player_choice,
        choice_b=ai_choice,
    )

    # Update session state
    session.history.append(round_result)
    session.current_round += 1
    session.is_over = round_result.is_battle_over
    session.winner_id = round_result.winner_id

    return round_result
