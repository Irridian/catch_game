import random
from typing import List, Tuple
from app.schemas.battle_schemas import (
    BodyZone,
    PetStats,
    TurnChoice,
    RoundOutcome,
    SingleAttackResult,
    RoundResult,
)


ZONE_NAMES_RU = {
    BodyZone.HEAD: "Голову",
    BodyZone.CHEST: "Грудь",
    BodyZone.FRONT_PAWS: "Передние лапы",
    BodyZone.BACK_PAWS: "Задние лапы",
    BodyZone.TAIL: "Хвост",
}


def calculate_effective_stats(stats: PetStats) -> Tuple[float, float, float]:
    """Calculates effective Might, Speed, Charm taking bird stat bonus into account."""
    might = float(stats.might)
    speed = float(stats.speed)
    charm = float(stats.charm)

    if stats.bird_stat_bonus:
        bonus = stats.bird_bonus_pct
        if stats.bird_stat_bonus.upper() == "MIGHT":
            might *= (1.0 + bonus)
        elif stats.bird_stat_bonus.upper() == "SPEED":
            speed *= (1.0 + bonus)
        elif stats.bird_stat_bonus.upper() == "CHARM":
            charm *= (1.0 + bonus)

    return might, speed, charm


def calculate_single_strike(
    attacker_id: str,
    defender_id: str,
    attacker_stats: PetStats,
    defender_stats: PetStats,
    attack_zone: BodyZone,
    defender_blocks: List[BodyZone],
) -> SingleAttackResult:
    """Calculates outcome and damage of a single attack direction."""
    att_might, att_speed, att_charm = calculate_effective_stats(attacker_stats)
    def_might, def_speed, def_charm = calculate_effective_stats(defender_stats)

    delta_might = att_might - def_might
    delta_speed = att_speed - def_speed
    delta_charm = att_charm - def_charm

    zone_name = ZONE_NAMES_RU.get(attack_zone, attack_zone.value)

    # 1. Dodge calculation (Speed)
    dodge_chance = 0.05 + max(0.0, 0.0075 * (def_speed - att_speed))
    dodge_chance = min(0.35, dodge_chance)

    if random.random() < dodge_chance:
        return SingleAttackResult(
            attacker_id=attacker_id,
            defender_id=defender_id,
            attack_zone=attack_zone,
            outcome=RoundOutcome.DODGED,
            damage_dealt=0,
            is_blocked=False,
            is_crit=False,
            is_dodge=True,
            is_feint=False,
            log_text=f"💨 {defender_id} ловко увернулся от удара в {zone_name}!",
        )

    # 2. Block & Feint (Charm)
    is_blocked_initially = attack_zone in defender_blocks
    is_feint = False
    is_blocked = is_blocked_initially

    if is_blocked_initially:
        feint_chance = max(0.0, 0.05 + 0.005 * delta_charm)
        feint_chance = min(0.25, feint_chance)
        if random.random() < feint_chance:
            is_feint = True
            is_blocked = False

    # 3. Base damage & Might multiplier
    base_attack = max(10.0, att_might * 1.5)
    might_multiplier = max(0.2, 1.0 + 0.02 * delta_might)
    raw_damage = base_attack * might_multiplier

    # 4. Critical hit (Speed)
    crit_chance = max(0.0, 0.05 + 0.005 * delta_speed)
    crit_chance = min(0.30, crit_chance)
    is_crit = random.random() < crit_chance

    if is_crit:
        raw_damage *= 1.5

    # 5. Block Handling (90% full block (0 damage), ~10% penetration chance bound to Might)
    is_penetrated_block = False
    if is_blocked:
        # Base penetration chance is 10% (+0.5% per point of Might advantage)
        penetrate_chance = max(0.03, min(0.30, 0.10 + 0.005 * delta_might))
        if random.random() < penetrate_chance:
            is_penetrated_block = True
            penetration_pct = max(0.15, min(0.40, 0.25 + 0.01 * delta_might))
            raw_damage *= penetration_pct
        else:
            raw_damage = 0.0

    # 6. RNG Variance (±10%)
    if is_blocked and not is_penetrated_block:
        final_damage = 0
    else:
        variance = random.uniform(0.90, 1.10)
        final_damage = max(1, int(round(raw_damage * variance)))

    # Determine outcome & log string
    if is_feint:
        outcome = RoundOutcome.FEINT
        log_text = f"✨ {attacker_id} совершил обманный финт и пробил в {zone_name} на {final_damage} урона!"
    elif is_blocked:
        outcome = RoundOutcome.BLOCKED
        if is_penetrated_block:
            log_text = f"🛡️⚡ Пробитие блока! Удар {attacker_id} в {zone_name} частично пробил защиту на {final_damage} урона."
        else:
            log_text = f"🛡️ БЛОК! {defender_id} полностью заблокировал удар в {zone_name}!"
    elif is_crit:
        outcome = RoundOutcome.CRITICAL_HIT
        log_text = f"💥 КРИТИЧЕСКИЙ УДАР! {attacker_id} нанес {final_damage} урона в {zone_name}!"
    else:
        outcome = RoundOutcome.HIT
        log_text = f"⚔️ {attacker_id} успешно нанес удар в {zone_name} на {final_damage} урона."

    return SingleAttackResult(
        attacker_id=attacker_id,
        defender_id=defender_id,
        attack_zone=attack_zone,
        outcome=outcome,
        damage_dealt=final_damage,
        is_blocked=is_blocked,
        is_crit=is_crit,
        is_dodge=False,
        is_feint=is_feint,
        log_text=log_text,
    )


def generate_ai_choice(opponent_stats: PetStats, history: List[RoundResult] = None) -> TurnChoice:
    """Generates autonomous AI choices for map encounters based on stats."""
    zones = list(BodyZone)
    might, speed, charm = calculate_effective_stats(opponent_stats)

    # Weighted attack zone selection
    if might >= speed and might >= charm:
        # Might archetype: prefers Head and Chest
        weights_attack = [0.35, 0.30, 0.15, 0.10, 0.10]
    elif speed >= might and speed >= charm:
        # Speed archetype: prefers Paws
        weights_attack = [0.15, 0.20, 0.35, 0.20, 0.10]
    else:
        # Charm archetype: prefers Tail & Back Paws
        weights_attack = [0.15, 0.15, 0.15, 0.25, 0.30]

    attack_zone = random.choices(zones, weights=weights_attack, k=1)[0]
    block_zones = random.sample(zones, 2)

    return TurnChoice(attack_zone=attack_zone, block_zones=block_zones)


def execute_round(
    round_number: int,
    pet_a_id: str,
    pet_b_id: str,
    pet_a_stats: PetStats,
    pet_b_stats: PetStats,
    choice_a: TurnChoice,
    choice_b: TurnChoice,
) -> RoundResult:
    """Executes a full simultaneous round between Pet A and Pet B."""
    attack_a = calculate_single_strike(
        attacker_id=pet_a_id,
        defender_id=pet_b_id,
        attacker_stats=pet_a_stats,
        defender_stats=pet_b_stats,
        attack_zone=choice_a.attack_zone,
        defender_blocks=choice_b.block_zones,
    )

    attack_b = calculate_single_strike(
        attacker_id=pet_b_id,
        defender_id=pet_a_id,
        attacker_stats=pet_b_stats,
        defender_stats=pet_a_stats,
        attack_zone=choice_b.attack_zone,
        defender_blocks=choice_a.block_zones,
    )

    new_hp_b = max(0, pet_b_stats.current_hp - attack_a.damage_dealt)
    new_hp_a = max(0, pet_a_stats.current_hp - attack_b.damage_dealt)

    pet_b_stats.current_hp = new_hp_b
    pet_a_stats.current_hp = new_hp_a

    is_over = (new_hp_a == 0) or (new_hp_b == 0)
    winner_id = None
    if is_over:
        if new_hp_a > 0:
            winner_id = pet_a_id
        elif new_hp_b > 0:
            winner_id = pet_b_id

    return RoundResult(
        round_number=round_number,
        pet_a_attack=attack_a,
        pet_b_attack=attack_b,
        pet_a_current_hp=new_hp_a,
        pet_b_current_hp=new_hp_b,
        is_battle_over=is_over,
        winner_id=winner_id,
    )
