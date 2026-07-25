-- 1. Add reward tracker column to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS last_sector_reward_claim TIMESTAMP WITH TIME ZONE;

-- 2. Hexagonal conversion functions (Axial coordinates q, r)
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
    
    RETURN rz;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- 3. Functions to convert q, r back to center lat, lon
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

-- 4. View for active sectors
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

-- 5. Stored procedure to claim daily rewards
CREATE OR REPLACE FUNCTION public.claim_sector_rewards()
RETURNS JSONB AS $$
DECLARE
    caller_id UUID;
    last_claim TIMESTAMP WITH TIME ZONE;
    hours_diff DOUBLE PRECISION;
    days_to_reward INTEGER;
    sectors_count INTEGER;
    total_coins_reward INTEGER := 0;
    rec RECORD;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
-- We will replace body during execution or keep it full.
-- Wait, let's write the full claim_sector_rewards here:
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
