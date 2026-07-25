-- Alter profiles table to change default coins from 100 to 0
ALTER TABLE public.profiles ALTER COLUMN coins SET DEFAULT 0;

-- Reset any starting coins for existing accounts that received 100 coins at signup
UPDATE public.profiles SET coins = 0 WHERE coins = 100;
