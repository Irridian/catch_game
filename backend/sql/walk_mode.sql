-- 1. Alter profiles table
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS level INTEGER DEFAULT 1;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS experience INTEGER DEFAULT 0;

-- Enforce grain_lures limit of 1
UPDATE public.profiles SET grain_lures = 1 WHERE grain_lures > 1;
ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_grain_lures_check;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_grain_lures_check CHECK (grain_lures >= 0 AND grain_lures <= 1);
ALTER TABLE public.profiles ALTER COLUMN grain_lures SET DEFAULT 0;

-- 2. Adjust registration to start with 0 grain_lures
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, username, grain_lures)
  VALUES (new.id, new.raw_user_meta_data->>'username', 0);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 3. Level calculator function
CREATE OR REPLACE FUNCTION public.xp_to_level(p_xp INTEGER)
RETURNS INTEGER AS $$
DECLARE
    curr_lvl INTEGER := 1;
    req_xp INTEGER;
BEGIN
    LOOP
        -- Cumulative XP to reach level curr_lvl + 1
        req_xp := 200 * curr_lvl + 350 * curr_lvl * (curr_lvl - 1) / 2;
        IF p_xp >= req_xp AND curr_lvl < 30 THEN
            curr_lvl := curr_lvl + 1;
        ELSE
            EXIT;
        END IF;
    END LOOP;
    RETURN curr_lvl;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- 4. Level-up Trigger
CREATE OR REPLACE FUNCTION public.handle_profile_xp_update()
RETURNS TRIGGER AS $$
DECLARE
    old_lvl INTEGER;
    new_lvl INTEGER;
BEGIN
    old_lvl := public.xp_to_level(old.experience);
    new_lvl := public.xp_to_level(new.experience);
    
    new.level := new_lvl;

    -- Apply leveling rewards
    IF new_lvl > old_lvl THEN
        -- Level 2 reward: +1 grain lure (bird lure)
        IF old_lvl < 2 AND new_lvl >= 2 THEN
            new.grain_lures := LEAST(1, new.grain_lures + 1);
        END IF;
        -- Level 4 reward: +2 pet slots
        IF old_lvl < 4 AND new_lvl >= 4 THEN
            new.max_pets_limit := new.max_pets_limit + 2;
        END IF;
        -- Level 6 reward: +1 battle limit
        IF old_lvl < 6 AND new_lvl >= 6 THEN
            new.max_battles_limit := new.max_battles_limit + 1;
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER on_profile_xp_update
  BEFORE UPDATE OF experience ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.handle_profile_xp_update();

-- 5. Alter caught_animals table to support walk buffs
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS walk_buff_type TEXT;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS walk_buff_value INTEGER DEFAULT 0;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS walk_buff_until TIMESTAMP WITH TIME ZONE;

-- 6. Create walks table
CREATE TABLE IF NOT EXISTS public.walks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    pet_id UUID NOT NULL REFERENCES public.caught_animals(id) ON DELETE CASCADE,
    start_time TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    duration_seconds INTEGER DEFAULT 0,
    distance_meters DOUBLE PRECISION DEFAULT 0.0,
    coins_gained INTEGER DEFAULT 0,
    xp_gained INTEGER DEFAULT 10,
    buff_type TEXT,
    buff_value INTEGER DEFAULT 0,
    buff_duration_minutes INTEGER DEFAULT 0,
    gps_path JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable RLS for walks
ALTER TABLE public.walks ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow users to read their own walks" 
ON public.walks FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Allow users to insert their own walks" 
ON public.walks FOR INSERT WITH CHECK (auth.uid() = user_id);

-- 7. Complete Walk RPC function
CREATE OR REPLACE FUNCTION public.complete_walk(
    p_pet_id UUID,
    p_distance_meters DOUBLE PRECISION,
    p_duration_seconds INTEGER,
    p_gps_path JSONB
)
RETURNS JSONB AS $$
DECLARE
    caller_id UUID;
    v_rarity TEXT;
    v_pet_level INTEGER;
    v_pet_exp INTEGER;
    v_rarity_mult DOUBLE PRECISION := 1.0;
    v_level_mult DOUBLE PRECISION := 1.0;
    v_req_meters DOUBLE PRECISION;
    v_req_seconds INTEGER;
    v_is_full_walk BOOLEAN := FALSE;
    v_coins_gained INTEGER := 0;
    v_user_xp_gained INTEGER := 0;
    v_pet_xp_gained INTEGER := 0;
    v_buff_type TEXT := NULL;
    v_buff_value INTEGER := 0;
    v_buff_duration INTEGER := 0;
    v_buff_until TIMESTAMP WITH TIME ZONE := NULL;
    v_random_buff_chance DOUBLE PRECISION;
    v_stat_to_buff INTEGER;
    v_walk_id UUID;
    v_pet_owner UUID;
    v_injured_until TIMESTAMP WITH TIME ZONE;
    v_last_walk TIMESTAMP WITH TIME ZONE;
    v_progress_ratio DOUBLE PRECISION;
    v_new_pet_level INTEGER;
    v_new_pet_exp INTEGER;
BEGIN
    caller_id := auth.uid();
    IF caller_id IS NULL THEN
        RAISE EXCEPTION 'Not authorized';
    END IF;

    -- Verify pet ownership and details
    SELECT user_id, injured_until, rarity, level, experience, last_walk_time
    INTO v_pet_owner, v_injured_until, v_rarity, v_pet_level, v_pet_exp, v_last_walk
    FROM public.caught_animals
    WHERE id = p_pet_id;

    IF v_pet_owner IS NULL THEN
        RAISE EXCEPTION 'Pet not found';
    END IF;

    IF v_pet_owner != caller_id THEN
        RAISE EXCEPTION 'Pet does not belong to user';
    END IF;

    IF v_injured_until IS NOT NULL AND v_injured_until > NOW() THEN
        RAISE EXCEPTION 'Pet is injured and cannot walk';
    END IF;

    -- Calculate requirements based on rarity and level
    CASE LOWER(COALESCE(v_rarity, 'foundling'))
        WHEN 'foundling' THEN v_rarity_mult := 1.0;  -- 500m / 300s (5 min)
        WHEN 'stray' THEN v_rarity_mult := 1.25;     -- 625m / 375s
        WHEN 'explorer' THEN v_rarity_mult := 1.5;   -- 750m / 450s
        WHEN 'aristocrat' THEN v_rarity_mult := 1.8; -- 900m / 540s
        WHEN 'phantom' THEN v_rarity_mult := 2.2;    -- 1100m / 660s
        ELSE v_rarity_mult := 1.0;
    END CASE;

    v_level_mult := 1.0 + (COALESCE(v_pet_level, 1) - 1) * 0.05;
    v_req_meters := 500.0 * v_rarity_mult * v_level_mult;
    v_req_seconds := FLOOR(300.0 * v_rarity_mult * v_level_mult)::INTEGER;

    -- Check if walk fulfills requirements
    IF p_distance_meters >= v_req_meters OR p_duration_seconds >= v_req_seconds THEN
        v_is_full_walk := TRUE;
    END IF;

    IF v_is_full_walk THEN
        -- Calculate rewards proportional to effort (1..10 coins/user XP, 5..10 pet XP)
        v_progress_ratio := GREATEST(p_distance_meters / v_req_meters, p_duration_seconds::DOUBLE PRECISION / v_req_seconds);
        v_coins_gained := LEAST(10, GREATEST(1, FLOOR(v_progress_ratio * 5 + random() * 3)::INTEGER));
        v_user_xp_gained := LEAST(10, GREATEST(1, FLOOR(v_progress_ratio * 5 + random() * 3)::INTEGER));
        v_pet_xp_gained := LEAST(10, GREATEST(5, FLOOR(5 + v_progress_ratio * 3 + random() * 2)::INTEGER));

        -- 30% chance for temporary buff
        v_random_buff_chance := random();
        IF v_random_buff_chance < 0.30 THEN
            v_stat_to_buff := floor(random() * 3)::INTEGER;
            v_buff_value := floor(random() * 11 + 5)::INTEGER;
            v_buff_duration := floor(random() * 71 + 30)::INTEGER;
            v_buff_until := NOW() + (v_buff_duration * INTERVAL '1 minute');

            IF v_stat_to_buff = 0 THEN
                v_buff_type := 'might';
            ELSIF v_stat_to_buff = 1 THEN
                v_buff_type := 'speed';
            ELSE
                v_buff_type := 'charm';
            END IF;
        END IF;

        -- Update Pet EXP, Level and Buff
        v_new_pet_exp := COALESCE(v_pet_exp, 0) + v_pet_xp_gained;
        v_new_pet_level := COALESCE(v_pet_level, 1);

        -- Pet Level Up threshold: level * 50 XP
        WHILE v_new_pet_exp >= (v_new_pet_level * 50) LOOP
            v_new_pet_exp := v_new_pet_exp - (v_new_pet_level * 50);
            v_new_pet_level := v_new_pet_level + 1;
        END LOOP;

        UPDATE public.caught_animals
        SET experience = v_new_pet_exp,
            level = v_new_pet_level,
            last_walk_time = NOW(),
            walk_buff_type = v_buff_type,
            walk_buff_value = v_buff_value,
            walk_buff_until = v_buff_until
        WHERE id = p_pet_id;

        -- Reward Player
        UPDATE public.profiles
        SET experience = experience + v_user_xp_gained,
            coins = coins + v_coins_gained
        WHERE id = caller_id;
    END IF;

    -- Insert walk record
    INSERT INTO public.walks (
        user_id, pet_id, duration_seconds, distance_meters,
        coins_gained, xp_gained, buff_type, buff_value,
        buff_duration_minutes, gps_path
    )
    VALUES (
        caller_id, p_pet_id, p_duration_seconds, p_distance_meters,
        v_coins_gained, v_user_xp_gained, v_buff_type, v_buff_value,
        v_buff_duration, p_gps_path
    )
    RETURNING id INTO v_walk_id;

    RETURN jsonb_build_object(
        'success', true,
        'is_full_walk', v_is_full_walk,
        'walk_id', v_walk_id,
        'coins_gained', v_coins_gained,
        'xp_gained', v_user_xp_gained,
        'pet_xp_gained', v_pet_xp_gained,
        'req_meters', v_req_meters,
        'req_seconds', v_req_seconds,
        'buff_type', v_buff_type,
        'buff_value', v_buff_value,
        'buff_duration_minutes', v_buff_duration
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 7. Lure Recharge Function & Lure Update Trigger
CREATE OR REPLACE FUNCTION public.recharge_user_lures(p_user_id UUID)
RETURNS void AS $$
DECLARE
    v_meat_lures INTEGER;
    v_last_use TIMESTAMP WITH TIME ZONE;
    v_hours_passed DOUBLE PRECISION;
    v_lures_to_add INTEGER;
    v_new_meat INTEGER;
BEGIN
    SELECT meat_lures, last_lure_use_time INTO v_meat_lures, v_last_use
    FROM public.profiles
    WHERE id = p_user_id;

    IF v_meat_lures < 3 AND v_last_use IS NOT NULL THEN
        v_hours_passed := EXTRACT(EPOCH FROM (NOW() - v_last_use)) / 3600.0;
        v_lures_to_add := FLOOR(v_hours_passed / 12.0)::INTEGER;
        
        IF v_lures_to_add > 0 THEN
            v_new_meat := LEAST(3, v_meat_lures + v_lures_to_add);
            UPDATE public.profiles
            SET meat_lures = v_new_meat,
                last_lure_use_time = CASE 
                    WHEN v_new_meat = 3 THEN NOW()
                    ELSE v_last_use + (v_lures_to_add * INTERVAL '12 hours')
                END
            WHERE id = p_user_id;
        END IF;
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.handle_profile_lure_update()
RETURNS TRIGGER AS $$
BEGIN
    -- If meat lures decreased
    IF NEW.meat_lures < OLD.meat_lures THEN
        -- If it was fully charged, start the recharge timer from now
        IF OLD.meat_lures >= 3 THEN
            NEW.last_lure_use_time := NOW();
        ELSE
            -- Otherwise, keep the existing recharge timer
            NEW.last_lure_use_time := OLD.last_lure_use_time;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS on_profile_lure_update ON public.profiles;
CREATE TRIGGER on_profile_lure_update
  BEFORE UPDATE OF meat_lures ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.handle_profile_lure_update();

-- 8. Increment defends for opponent pets (Defeated or victorious)
CREATE OR REPLACE FUNCTION public.increment_opponent_defends(p_pet_id UUID, p_is_win BOOLEAN)
RETURNS void AS $$
BEGIN
    IF p_is_win THEN
        -- If the attacker lost, the defender (opponent) won!
        UPDATE public.caught_animals
        SET defends_won = COALESCE(defends_won, 0) + 1
        WHERE id = p_pet_id;
    ELSE
        -- If the attacker won, the defender (opponent) lost!
        UPDATE public.caught_animals
        SET defends_lost = COALESCE(defends_lost, 0) + 1
        WHERE id = p_pet_id;
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

