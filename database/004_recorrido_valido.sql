BEGIN;
ALTER TABLE public.sesiones ADD COLUMN IF NOT EXISTS valido boolean;
UPDATE public.sesiones SET valido = coalesce(distancia_m, 0) >= 300
    WHERE fin IS NOT NULL AND valido IS NULL;
COMMIT;
