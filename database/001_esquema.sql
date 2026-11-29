BEGIN;

CREATE TABLE public.dispositivos (
    id text PRIMARY KEY CHECK (id ~ '^[a-z0-9-]{1,80}$'),
    supervisor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    nombre text NOT NULL,
    token_sha256 text NOT NULL UNIQUE CHECK (token_sha256 ~ '^[a-f0-9]{64}$'),
    limite_velocidad_kmh integer NOT NULL DEFAULT 80
        CHECK (limite_velocidad_kmh BETWEEN 10 AND 200),
    visto_en timestamptz,
    posicion_latitud double precision CHECK (posicion_latitud BETWEEN -90 AND 90),
    posicion_longitud double precision CHECK (posicion_longitud BETWEEN -180 AND 180),
    posicion_velocidad_kmh double precision,
    posicion_fecha timestamptz,
    bateria_porcentaje integer CHECK (bateria_porcentaje BETWEEN 0 AND 100),
    bateria_cargando boolean,
    bateria_fecha timestamptz,
    zona_latitud double precision CHECK (zona_latitud BETWEEN -90 AND 90),
    zona_longitud double precision CHECK (zona_longitud BETWEEN -180 AND 180),
    zona_radio_m integer CHECK (zona_radio_m BETWEEN 100 AND 500000),
    creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.conductores (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    supervisor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    nombre text NOT NULL CHECK (length(trim(nombre)) BETWEEN 1 AND 80),
    activo boolean NOT NULL DEFAULT true,
    rostro_registrado boolean NOT NULL DEFAULT false,
    descriptores jsonb,
    rostro_actualizado timestamptz,
    creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.sesiones (
    id uuid PRIMARY KEY,
    dispositivo_id text NOT NULL REFERENCES public.dispositivos(id) ON DELETE CASCADE,
    inicio timestamptz NOT NULL,
    fin timestamptz,
    verificacion text CHECK (verificacion IN ('autorizado', 'no_reconocido', 'no_concluyente')),
    conductor_id uuid REFERENCES public.conductores(id) ON DELETE SET NULL,
    distancia_m double precision CHECK (distancia_m IS NULL OR distancia_m >= 0),
    valido boolean,
    recibido_en timestamptz NOT NULL DEFAULT now(),
    UNIQUE (id, dispositivo_id)
);
CREATE INDEX sesiones_por_dispositivo ON public.sesiones (dispositivo_id, inicio DESC);

CREATE TABLE public.puntos (
    id uuid PRIMARY KEY,
    sesion_id uuid NOT NULL,
    dispositivo_id text NOT NULL,
    fecha timestamptz NOT NULL,
    latitud double precision NOT NULL CHECK (latitud BETWEEN -90 AND 90),
    longitud double precision NOT NULL CHECK (longitud BETWEEN -180 AND 180),
    velocidad_kmh double precision CHECK (velocidad_kmh IS NULL OR velocidad_kmh >= 0),
    satelites integer,
    hdop double precision,
    FOREIGN KEY (sesion_id, dispositivo_id)
        REFERENCES public.sesiones (id, dispositivo_id) ON DELETE CASCADE
);
CREATE INDEX puntos_por_sesion ON public.puntos (sesion_id, fecha);
CREATE INDEX puntos_por_dispositivo ON public.puntos (dispositivo_id, fecha DESC);

CREATE TABLE public.comandos (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    dispositivo_id text NOT NULL REFERENCES public.dispositivos(id) ON DELETE CASCADE,
    tipo text NOT NULL CHECK (tipo IN ('foto', 'video', 'registro_rostro')),
    conductor_id uuid REFERENCES public.conductores(id) ON DELETE CASCADE,
    estado text NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente', 'completado', 'fallido', 'expirado')),
    error text,
    solicitado_por uuid REFERENCES auth.users(id) ON DELETE SET NULL,
    creado_en timestamptz NOT NULL DEFAULT now(),
    actualizado_en timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT comandos_conductor_check CHECK ((tipo = 'registro_rostro') = (conductor_id IS NOT NULL))
);
CREATE INDEX comandos_pendientes ON public.comandos (dispositivo_id, creado_en)
    WHERE estado = 'pendiente';

CREATE TABLE public.alertas (
    id uuid PRIMARY KEY,
    dispositivo_id text NOT NULL REFERENCES public.dispositivos(id) ON DELETE CASCADE,
    sesion_id uuid,
    tipo text NOT NULL CHECK (tipo IN ('conductor_no_reconocido', 'verificacion_no_concluyente',
                                    'exceso_velocidad', 'bateria_baja',
                                    'fuera_de_zona')),
    fecha timestamptz NOT NULL,
    latitud double precision CHECK (latitud BETWEEN -90 AND 90),
    longitud double precision CHECK (longitud BETWEEN -180 AND 180),
    detalle jsonb NOT NULL DEFAULT '{}',
    leida boolean NOT NULL DEFAULT false,
    recibido_en timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (sesion_id, dispositivo_id)
        REFERENCES public.sesiones (id, dispositivo_id) ON DELETE CASCADE
);
CREATE INDEX alertas_por_dispositivo ON public.alertas (dispositivo_id, fecha DESC);
CREATE INDEX alertas_pendientes ON public.alertas (dispositivo_id) WHERE NOT leida;

CREATE TABLE public.evidencias (
    id uuid PRIMARY KEY,
    dispositivo_id text NOT NULL REFERENCES public.dispositivos(id) ON DELETE CASCADE,
    sesion_id uuid,
    comando_id uuid REFERENCES public.comandos(id) ON DELETE SET NULL,
    tipo text NOT NULL CHECK (tipo IN ('foto', 'video')),
    ruta text NOT NULL,
    sha256 text NOT NULL CHECK (sha256 ~ '^[a-f0-9]{64}$'),
    bytes integer NOT NULL CHECK (bytes > 0),
    fecha timestamptz NOT NULL,
    latitud double precision CHECK (latitud BETWEEN -90 AND 90),
    longitud double precision CHECK (longitud BETWEEN -180 AND 180),
    recibido_en timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (sesion_id, dispositivo_id)
        REFERENCES public.sesiones (id, dispositivo_id) ON DELETE CASCADE
);
CREATE INDEX evidencias_por_dispositivo ON public.evidencias (dispositivo_id, fecha DESC);

DO $$
DECLARE tabla text;
BEGIN
    FOREACH tabla IN ARRAY ARRAY['dispositivos', 'conductores', 'sesiones', 'puntos',
                                 'comandos', 'alertas', 'evidencias'] LOOP
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', tabla);
        EXECUTE format('REVOKE ALL ON public.%I FROM anon, authenticated', tabla);
        EXECUTE format('GRANT ALL ON public.%I TO service_role', tabla);
    END LOOP;
END $$;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('dashguard-evidencias', 'dashguard-evidencias', false, 10485760,
        ARRAY['image/jpeg', 'video/mp4'])
ON CONFLICT (id) DO NOTHING;

COMMIT;
