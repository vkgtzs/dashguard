-- Version beta: limite aplicado en el dispositivo (RF-02), distancia parcial (RF-16)
-- y consentimiento informado del conductor (RNF-09)
BEGIN;
ALTER TABLE public.dispositivos
    ADD COLUMN IF NOT EXISTS limite_aplicado_kmh integer CHECK (limite_aplicado_kmh BETWEEN 10 AND 200),
    ADD COLUMN IF NOT EXISTS limite_aplicado_en timestamptz;

ALTER TABLE public.sesiones
    ADD COLUMN IF NOT EXISTS distancia_parcial boolean;

ALTER TABLE public.conductores
    ADD COLUMN IF NOT EXISTS consentimiento_en timestamptz;
COMMIT;
