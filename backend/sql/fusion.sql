-- RPC Функция Слияния питомцев (Pet Fusion)
-- Игрок объединяет 5 питомцев одного вида (cat или dog) и одной редкости.
-- 1 Основной питомец переходит на следующий ранг редкости, 4 питомца удаляются.
-- Уровень питомца и опыт СОХРАНЯЮТСЯ, а все статы за уровни пересчитываются в нераспределенные stat_points!

CREATE OR REPLACE FUNCTION public.fuse_pets(
    p_main_pet_id UUID,
    p_sacrificed_pet_ids UUID[]
)
RETURNS JSONB AS $$
DECLARE
    v_caller_id UUID;
    v_user_level INTEGER;
    v_user_coins INTEGER;
    v_main_pet RECORD;
    v_sacrificed_count INTEGER;
    v_next_rarity TEXT;
    v_stat_min INTEGER;
    v_stat_max INTEGER;
    v_new_might INTEGER;
    v_new_speed INTEGER;
    v_new_charm INTEGER;
    v_unallocated_points INTEGER;
    v_sac_pet RECORD;
BEGIN
    -- 1. Проверка авторизации
    v_caller_id := auth.uid();
    IF v_caller_id IS NULL THEN
        RAISE EXCEPTION 'Not authorized';
    END IF;

    -- 2. Проверка количества пожертвованных питомцев
    v_sacrificed_count := array_length(p_sacrificed_pet_ids, 1);
    IF v_sacrificed_count IS NULL OR v_sacrificed_count != 4 THEN
        RAISE EXCEPTION 'Exactly 4 sacrificed pets are required for fusion';
    END IF;

    -- 3. Проверка уровня игрока и баланса монет
    SELECT level, coins INTO v_user_level, v_user_coins
    FROM public.profiles
    WHERE id = v_caller_id;

    IF v_user_level IS NULL OR v_user_level < 8 THEN
        RAISE EXCEPTION 'Pet Fusion requires Seeker Level 8 or higher';
    END IF;

    IF v_user_coins IS NULL OR v_user_coins < 1000 THEN
        RAISE EXCEPTION 'Insufficient coins. Fusion costs 1000 coins';
    END IF;

    -- 4. Получение данных главного питомца (включая его level и experience)
    SELECT id, user_id, animal_type, rarity, might, speed, charm, level, experience
    INTO v_main_pet
    FROM public.caught_animals
    WHERE id = p_main_pet_id;

    IF v_main_pet IS NULL THEN
        RAISE EXCEPTION 'Main pet not found';
    END IF;

    IF v_main_pet.user_id != v_caller_id THEN
        RAISE EXCEPTION 'Main pet does not belong to user';
    END IF;

    -- 5. Проверка типа животного (ПТИЦ ОБЪЕДИНЯТЬ НЕЛЬЗЯ)
    IF v_main_pet.animal_type NOT IN ('cat', 'dog') THEN
        RAISE EXCEPTION 'Birds cannot be fused. Only cats and dogs can be fused';
    END IF;

    -- 6. Вычисление следующего ранга редкости
    CASE LOWER(v_main_pet.rarity)
        WHEN 'foundling' THEN 
            v_next_rarity := 'stray';
            v_stat_min := 11; v_stat_max := 20;
        WHEN 'stray' THEN 
            v_next_rarity := 'explorer';
            v_stat_min := 21; v_stat_max := 30;
        WHEN 'explorer' THEN 
            v_next_rarity := 'aristocrat';
            v_stat_min := 31; v_stat_max := 40;
        WHEN 'aristocrat' THEN 
            v_next_rarity := 'phantom';
            v_stat_min := 41; v_stat_max := 50;
        ELSE 
            RAISE EXCEPTION 'Pet is already at maximum rarity rank (Phantom)';
    END CASE;

    -- 7. Проверка пожертвованных питомцев (должны принадлежать пользователю, иметь тот же animal_type и rarity)
    FOR v_sac_pet IN 
        SELECT id, user_id, animal_type, rarity 
        FROM public.caught_animals 
        WHERE id = ANY(p_sacrificed_pet_ids)
    LOOP
        IF v_sac_pet.user_id != v_caller_id THEN
            RAISE EXCEPTION 'Sacrificed pet % does not belong to user', v_sac_pet.id;
        END IF;

        IF v_sac_pet.animal_type != v_main_pet.animal_type THEN
            RAISE EXCEPTION 'All pets in fusion must be of the same animal type (%)', v_main_pet.animal_type;
        END IF;

        IF LOWER(v_sac_pet.rarity) != LOWER(v_main_pet.rarity) THEN
            RAISE EXCEPTION 'All pets in fusion must have the same rarity rank (%)', v_main_pet.rarity;
        END IF;

        IF v_sac_pet.id = p_main_pet_id THEN
            RAISE EXCEPTION 'Main pet cannot be in the sacrificed list';
        END IF;
    END LOOP;

    -- Убедимся, что найдены все 4 пожертвованных питомца
    IF (SELECT count(DISTINCT id) FROM public.caught_animals WHERE id = ANY(p_sacrificed_pet_ids)) != 4 THEN
        RAISE EXCEPTION 'Invalid sacrificed pet IDs provided';
    END IF;

    -- 8. Генерируем новые базовые статы в диапазоне нового ранга
    v_new_might := floor(random() * (v_stat_max - v_stat_min + 1) + v_stat_min)::INTEGER;
    v_new_speed := floor(random() * (v_stat_max - v_stat_min + 1) + v_stat_min)::INTEGER;
    v_new_charm := floor(random() * (v_stat_max - v_stat_min + 1) + v_stat_min)::INTEGER;

    -- 9. Рассчитываем нераспределенные статы: за каждый уровень выше 1-го дается (Level - 1) * 3 очка!
    v_unallocated_points := GREATEST(0, (COALESCE(v_main_pet.level, 1) - 1) * 3);

    -- 10. Выполняем транзакцию:
    -- а) Списываем 1000 монет
    UPDATE public.profiles
    SET coins = coins - 1000
    WHERE id = v_caller_id;

    -- б) Удаляем 4 пожертвованных питомца
    DELETE FROM public.caught_animals
    WHERE id = ANY(p_sacrificed_pet_ids);

    -- в) Обновляем основного питомца:
    --    - Сохраняется level и experience
    --    - Редкость повышается до v_next_rarity
    --    - Базовые статы задаются диапазоном нового ранга
    --    - Все очки за уровни возвращаются в stat_points для свободного распределения игроком!
    UPDATE public.caught_animals
    SET rarity = v_next_rarity,
        might = v_new_might,
        speed = v_new_speed,
        charm = v_new_charm,
        stat_points = v_unallocated_points
    WHERE id = p_main_pet_id;

    RETURN jsonb_build_object(
        'success', true,
        'main_pet_id', p_main_pet_id,
        'new_rarity', v_next_rarity,
        'might', v_new_might,
        'speed', v_new_speed,
        'charm', v_new_charm,
        'level', COALESCE(v_main_pet.level, 1),
        'stat_points', v_unallocated_points,
        'message', 'Fusion successful! Main pet evolved to ' || v_next_rarity || ' and reset stat points for reallocation!'
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
