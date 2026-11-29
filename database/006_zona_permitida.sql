-- Zona permitida (geocerca circular) por vehiculo y alerta al salir de ella.
BEGIN;
ALTER TABLE public.dispositivos
    ADD COLUMN IF NOT EXISTS zona_latitud double precision CHECK (zona_latitud BETWEEN -90 AND 90),
    ADD COLUMN IF NOT EXISTS zona_longitud double precision CHECK (zona_longitud BETWEEN -180 AND 180),
    ADD COLUMN IF NOT EXISTS zona_radio_m integer CHECK (zona_radio_m BETWEEN 100 AND 500000);

ALTER TABLE public.alertas DROP CONSTRAINT IF EXISTS alertas_tipo_check;
ALTER TABLE public.alertas ADD CONSTRAINT alertas_tipo_check
    CHECK (tipo IN ('conductor_no_reconocido', 'verificacion_no_concluyente', 'exceso_velocidad',
                    'bateria_baja', 'fuera_de_zona'));
COMMIT;
