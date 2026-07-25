-- 1. Таблица профилей пользователей (расширение стандартной таблицы пользователей Supabase auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    username TEXT UNIQUE,
    meat_lures INTEGER DEFAULT 3 CHECK (meat_lures >= 0 AND meat_lures <= 3),
    grain_lures INTEGER DEFAULT 0 CHECK (grain_lures >= 0 AND grain_lures <= 1),
    last_lure_use_time TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Настройка RLS (Row Level Security) для профилей
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow public read access to profiles" 
ON public.profiles FOR SELECT USING (true);

CREATE POLICY "Allow users to update their own profile" 
ON public.profiles FOR UPDATE USING (auth.uid() = id);

-- Автоматическое создание профиля при регистрации нового пользователя в auth.users
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, username)
  VALUES (new.id, new.raw_user_meta_data->>'username');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();


-- 2. Таблица пойманных существ (Карточек)
CREATE TABLE IF NOT EXISTS public.caught_animals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    animal_type VARCHAR(10) NOT NULL CHECK (animal_type IN ('cat', 'dog', 'bird')),
    rarity VARCHAR(20) NOT NULL CHECK (rarity IN ('foundling', 'stray', 'explorer', 'aristocrat', 'phantom')),
    original_photo_url TEXT NOT NULL,
    cutout_photo_url TEXT NOT NULL,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    injured_until TIMESTAMP WITH TIME ZONE
);

-- Индексы для оптимизации выборки по карте и пользователю
CREATE INDEX IF NOT EXISTS idx_caught_animals_user_id ON public.caught_animals(user_id);
CREATE INDEX IF NOT EXISTS idx_caught_animals_geo ON public.caught_animals(latitude, longitude) 
    WHERE latitude IS NOT NULL AND longitude IS NOT NULL;

ALTER TABLE public.caught_animals ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow public read access to caught animals" 
ON public.caught_animals FOR SELECT USING (true);

CREATE POLICY "Allow users to insert their own caught animals" 
ON public.caught_animals FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Allow users to delete their own caught animals" 
ON public.caught_animals FOR DELETE USING (auth.uid() = user_id);

CREATE POLICY "Allow users to update their own caught animals" 
ON public.caught_animals FOR UPDATE USING (auth.uid() = user_id);


-- 3. Таблица мультиязычных переводов для карточек (EN, RU, FR, DE, ES)
CREATE TABLE IF NOT EXISTS public.caught_animal_translations (
    animal_id UUID NOT NULL REFERENCES public.caught_animals(id) ON DELETE CASCADE,
    language_code VARCHAR(5) NOT NULL CHECK (language_code IN ('en', 'ru', 'fr', 'de', 'es')),
    name TEXT NOT NULL,
    description TEXT NOT NULL,
    personality_traits JSONB DEFAULT '{}'::jsonb,
    PRIMARY KEY (animal_id, language_code)
);

ALTER TABLE public.caught_animal_translations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow public read access to translations" 
ON public.caught_animal_translations FOR SELECT USING (true);

CREATE POLICY "Allow users to insert translations for their animals" 
ON public.caught_animal_translations FOR INSERT WITH CHECK (
    EXISTS (
        SELECT 1 FROM public.caught_animals 
        WHERE id = animal_id AND user_id = auth.uid()
    )
);


-- 4. Таблица логов расходов на AI
CREATE TABLE IF NOT EXISTS public.ai_usage_logs (
    id BIGSERIAL PRIMARY KEY,
    user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    model_name TEXT NOT NULL,
    tokens_input INTEGER NOT NULL,
    tokens_output INTEGER NOT NULL,
    cost_usd NUMERIC(10, 6) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- RLS для логов AI (доступны только суперпользователям/сервисной роли, обычные юзеры не видят чужие логи)
ALTER TABLE public.ai_usage_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow admins to read logs" 
ON public.ai_usage_logs FOR SELECT USING (false); -- Будет доступно только через Service Role

-- Migrations for leveling system and top bar header
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS coins INTEGER DEFAULT 100;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS max_pets_limit INTEGER DEFAULT 3;

ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS might INTEGER;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS speed INTEGER;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS charm INTEGER;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS level INTEGER DEFAULT 1;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS experience INTEGER DEFAULT 0;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS stat_points INTEGER DEFAULT 0;

-- Migrations for daily battles limit
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS battles_fought_today INTEGER DEFAULT 0;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS max_battles_limit INTEGER DEFAULT 3;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS last_battle_reset_time TIMESTAMP WITH TIME ZONE DEFAULT NOW();

-- Migrations for battle stats tracking
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS battles_won INTEGER DEFAULT 0;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS battles_lost INTEGER DEFAULT 0;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS defends_won INTEGER DEFAULT 0;
ALTER TABLE public.caught_animals ADD COLUMN IF NOT EXISTS defends_lost INTEGER DEFAULT 0;

-- 5. МИГРАЦИЯ ДЛЯ СЕКТОРОВ И НАГРАД

-- Добавление колонки отслеживания наград
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS last_sector_reward_claim TIMESTAMP WITH TIME ZONE;

-- Функции перевода координат в q, r гексагональной сетки
CREATE OR REPLACE FUNCTION public.latlon_to_hex_q(lat DOUBLE PRECISION, lon DOUBLE PRECISION, size DOUBLE PRECISION DEFAULT 0.001)
RETURNS INTEGER AS $$
DECLARE
    lat_rad DOUBLE PRECISION;
    cos_lat DOUBLE PRECISION;
    x DOUBLE PRECISION;
    y DOUBLE PRECISION;
    q DOUBLE PRECISION;
    r DOUBLE PRECISION;
    rx INTEGER;
    ry INTEGER;
    rz INTEGER;
    x_diff DOUBLE PRECISION;
    y_diff DOUBLE PRECISION;
    z_diff DOUBLE PRECISION;
BEGIN
    lat_rad := lat * 3.141592653589793 / 180.0;
    cos_lat := cos(lat_rad);
    IF cos_lat < 0.01 THEN
        cos_lat := 0.01;
    END IF;
    
    x := lon * cos_lat;
    y := lat;
    
    q := (sqrt(3.0) / 3.0 * x - 1.0 / 3.0 * y) / size;
    r := (2.0 / 3.0 * y) / size;
    
    rx := round(q);
    rz := round(r);
    ry := round(-q - r);
    
    x_diff := abs(rx - q);
    z_diff := abs(rz - r);
    y_diff := abs(ry - (-q - r));
    
    IF x_diff > y_diff AND x_diff > z_diff THEN
        rx := -ry - rz;
    ELSIF y_diff > z_diff THEN
        -- ry is not needed
    ELSE
        rz := -rx - ry;
    END IF;
    
    RETURN rx;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

CREATE OR REPLACE FUNCTION public.latlon_to_hex_r(lat DOUBLE PRECISION, lon DOUBLE PRECISION, size DOUBLE PRECISION DEFAULT 0.001)
RETURNS INTEGER AS $$
DECLARE
    lat_rad DOUBLE PRECISION;
    cos_lat DOUBLE PRECISION;
    x DOUBLE PRECISION;
    y DOUBLE PRECISION;
    q DOUBLE PRECISION;
    r DOUBLE PRECISION;
    rx INTEGER;
    rz INTEGER;
    x_diff DOUBLE PRECISION;
    y_diff DOUBLE PRECISION;
    z_diff DOUBLE PRECISION;
BEGIN
    lat_rad := lat * 3.141592653589793 / 180.0;
    cos_lat := cos(lat_rad);
    IF cos_lat < 0.01 THEN
        cos_lat := 0.01;
    END IF;
    
    x := lon * cos_lat;
    y := lat;
    
    q := (sqrt(3.0) / 3.0 * x - 1.0 / 3.0 * y) / size;
    r := (2.0 / 3.0 * y) / size;
    
    rx := round(q);
    rz := round(r);
    ry := round(-q - r);
    
    x_diff := abs(rx - q);
    z_diff := abs(rz - r);
    y_diff := abs(ry - (-q - r));
    
    IF x_diff > y_diff AND x_diff > z_diff THEN
        rx := -ry - rz;
    ELSIF y_diff > z_diff THEN
        -- ry is not needed
    ELSE
        rz := -rx - ry;
    END IF;
    
    RETURN rz;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Функции перевода q, r обратно в координаты центра
CREATE OR REPLACE FUNCTION public.hex_to_lat(q INTEGER, r INTEGER, size DOUBLE PRECISION DEFAULT 0.001)
RETURNS DOUBLE PRECISION AS $$
BEGIN
    RETURN size * 1.5 * r;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

CREATE OR REPLACE FUNCTION public.hex_to_lon(q INTEGER, r INTEGER, size DOUBLE PRECISION DEFAULT 0.001)
RETURNS DOUBLE PRECISION AS $$
DECLARE
    lat DOUBLE PRECISION;
    lat_rad DOUBLE PRECISION;
    cos_lat DOUBLE PRECISION;
    x DOUBLE PRECISION;
BEGIN
    lat := size * 1.5 * r;
    lat_rad := lat * 3.141592653589793 / 180.0;
    cos_lat := cos(lat_rad);
    IF cos_lat < 0.01 THEN
        cos_lat := 0.01;
    END IF;
    x := size * (sqrt(3.0) * q + sqrt(3.0) / 2.0 * r);
    RETURN x / cos_lat;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Представление для отображения состояния секторов
CREATE OR REPLACE VIEW public.v_sectors AS
WITH sector_pet_counts AS (
    SELECT 
        latlon_to_hex_q(latitude, longitude) AS q,
        latlon_to_hex_r(latitude, longitude) AS r,
        user_id,
        count(*) AS pet_count
    FROM public.caught_animals
    WHERE latitude IS NOT NULL AND longitude IS NOT NULL
    GROUP BY 1, 2, 3
),
ranked_users AS (
    SELECT 
        q, r, user_id, pet_count,
        row_number() OVER (PARTITION BY q, r ORDER BY pet_count DESC) as rn
    FROM sector_pet_counts
)
SELECT 
    ru.q, ru.r,
    public.hex_to_lat(ru.q, ru.r) as center_lat,
    public.hex_to_lon(ru.q, ru.r) as center_lon,
    ru.user_id as top_user_id,
    ru.pet_count as top_pet_count,
    COALESCE(
        (SELECT pet_count FROM sector_pet_counts WHERE q = ru.q AND r = ru.r AND user_id != ru.user_id ORDER BY pet_count DESC LIMIT 1),
        0
    ) as competitor_pet_count,
    (SELECT sum(pet_count) FROM sector_pet_counts WHERE q = ru.q AND r = ru.r) as total_pets,
    EXISTS (
        SELECT 1 FROM sector_pet_counts 
        WHERE q = ru.q AND r = ru.r AND user_id != ru.user_id AND pet_count = ru.pet_count
    ) as is_tie
FROM ranked_users ru
WHERE ru.rn = 1;

-- Функция сбора наград
CREATE OR REPLACE FUNCTION public.claim_sector_rewards()
RETURNS JSONB AS $$
DECLARE
    caller_id UUID;
    last_claim TIMESTAMP WITH TIME ZONE;
    hours_diff DOUBLE PRECISION;
    days_to_reward INTEGER;
    sectors_count INTEGER;
    total_coins_reward INTEGER := 0;
    total_xp_reward INTEGER := 0;
BEGIN
    caller_id := auth.uid();
    IF caller_id IS NULL THEN
        RAISE EXCEPTION 'Not authorized';
    END IF;
    
    SELECT COALESCE(last_sector_reward_claim, created_at, NOW())
    INTO last_claim
    FROM public.profiles
    WHERE id = caller_id;
    
    hours_diff := EXTRACT(EPOCH FROM (NOW() - last_claim)) / 3600.0;
    days_to_reward := floor(hours_diff / 24.0)::INTEGER;
    
    IF days_to_reward < 1 THEN
        RETURN jsonb_build_object(
            'success', false,
            'days_rewarded', 0,
            'coins_gained', 0,
            'message', 'Rewards already claimed today'
        );
    END IF;
    
    SELECT count(*)::INTEGER INTO sectors_count
    FROM public.v_sectors
    WHERE top_user_id = caller_id AND top_pet_count > 3 AND is_tie = false;
    
    IF sectors_count = 0 THEN
        UPDATE public.profiles
        SET last_sector_reward_claim = NOW()
        WHERE id = caller_id;
        
        RETURN jsonb_build_object(
            'success', true,
            'days_rewarded', days_to_reward,
            'coins_gained', 0,
            'message', 'No captured sectors to claim rewards from'
        );
    END IF;
    
    total_coins_reward := sectors_count * 10 * days_to_reward;
    total_xp_reward := sectors_count * 15 * days_to_reward;
    
    UPDATE public.profiles
    SET coins = coins + total_coins_reward,
        experience = experience + total_xp_reward,
        last_sector_reward_claim = NOW()
    WHERE id = caller_id;
    
    RETURN jsonb_build_object(
        'success', true,
        'days_rewarded', days_to_reward,
        'coins_gained', total_coins_reward,
        'xp_gained', total_xp_reward,
        'sectors_count', sectors_count,
        'message', 'Successfully claimed daily rewards'
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 6. WALK MODE & LEVELING SYSTEM MIGRATIONS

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
    di-- Complete Walk RPC function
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

    CASE LOWER(COALESCE(v_rarity, 'foundling'))
        WHEN 'foundling' THEN v_rarity_mult := 1.0;
        WHEN 'stray' THEN v_rarity_mult := 1.25;
        WHEN 'explorer' THEN v_rarity_mult := 1.5;
        WHEN 'aristocrat' THEN v_rarity_mult := 1.8;
        WHEN 'phantom' THEN v_rarity_mult := 2.2;
        ELSE v_rarity_mult := 1.0;
    END CASE;

    v_level_mult := 1.0 + (COALESCE(v_pet_level, 1) - 1) * 0.05;
    v_req_meters := 500.0 * v_rarity_mult * v_level_mult;
    v_req_seconds := FLOOR(300.0 * v_rarity_mult * v_level_mult)::INTEGER;

    IF p_distance_meters >= v_req_meters OR p_duration_seconds >= v_req_seconds THEN
        v_is_full_walk := TRUE;
    END IF;

    IF v_is_full_walk THEN
        v_progress_ratio := GREATEST(p_distance_meters / v_req_meters, p_duration_seconds::DOUBLE PRECISION / v_req_seconds);
        v_coins_gained := LEAST(10, GREATEST(1, FLOOR(v_progress_ratio * 5 + random() * 3)::INTEGER));
        v_user_xp_gained := LEAST(10, GREATEST(1, FLOOR(v_progress_ratio * 5 + random() * 3)::INTEGER));
        v_pet_xp_gained := LEAST(10, GREATEST(5, FLOOR(5 + v_progress_ratio * 3 + random() * 2)::INTEGER));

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

        v_new_pet_exp := COALESCE(v_pet_exp, 0) + v_pet_xp_gained;
        v_new_pet_level := COALESCE(v_pet_level, 1);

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

        UPDATE public.profiles
        SET experience = experience + v_user_xp_gained,
            coins = coins + v_coins_gained
        WHERE id = caller_id;
    END IF;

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
$$ LANGUAGE plpgsql SECURITY DEFINER;ained, 10, v_buff_type, v_buff_value,
        v_buff_duration, p_gps_path
    )
    RETURNING id INTO v_walk_id;

    -- 4. Reward player: 10 XP + coins
    UPDATE public.profiles
    SET experience = experience + 10,
        coins = coins + v_coins_gained
    WHERE id = caller_id;

    RETURN jsonb_build_object(
        'success', true,
        'walk_id', v_walk_id,
        'coins_gained', v_coins_gained,
        'xp_gained', 10,
        'buff_type', v_buff_type,
        'buff_value', v_buff_value,
        'buff_duration_minutes', v_buff_duration
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Remove starting coins
ALTER TABLE public.profiles ALTER COLUMN coins SET DEFAULT 0;
UPDATE public.profiles SET coins = 0 WHERE coins = 100;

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


