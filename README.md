# DashGuard

Sistema de monitoreo y supervisión vehicular. Un dispositivo instalado en el vehículo verifica el rostro del conductor, registra el recorrido con GPS, detecta excesos de velocidad y toma fotos o videos cortos bajo pedido. La información se envía a un backend en la nube y el supervisor la consulta desde una aplicación móvil.

Versión: **0.2.0-beta**

## Estructura del repositorio

| Carpeta | Contenido |
|---|---|
| `esp32/dashguard_energia` | Firmware del ESP32-C3 SuperMini (C, ESP-IDF): MPU-6050, deep sleep y encendido de la Raspberry |
| `raspberryfiles` | Servicio del dispositivo en la Raspberry Pi Zero 2 W (Python): GPS, cámara, verificación facial, recorridos, alertas y sincronización |
| `raspberryfiles/pruebas` | Pruebas unitarias y de módulos del dispositivo |
| `backend` | API REST (Node.js y Express) desplegada en Render |
| `backend/test` | Pruebas del backend |
| `database` | Scripts SQL de la base de datos en Supabase, en orden de aplicación |
| `mobile` | Aplicación del supervisor (Flutter, Android) |
| `docs` | Talleres del proyecto |

## Tecnologías y versiones

| Componente | Tecnología |
|---|---|
| Firmware | ESP-IDF 5.3 o posterior, C |
| Dispositivo | Raspberry Pi OS, Python 3, Picamera2, OpenCV DNN (YuNet y SFace), pyserial, smbus, gpiozero, SQLite |
| Backend | Node.js 24, Express 5, @supabase/supabase-js 2 |
| Base de datos | Supabase: PostgreSQL, Auth y Storage (bucket privado) |
| Aplicación | Flutter (Dart 3.14), flutter_map con OpenStreetMap |

## Configuración

La configuración está separada del código y ningún secreto se guarda en el repositorio.

| Componente | Archivo | Ejemplo |
|---|---|---|
| Backend | `backend/.env` | `backend/.env.example` |
| Dispositivo | `~/dashguard/config/dispositivo.json` en la Raspberry | `raspberryfiles/dispositivo.example.json` |
| Aplicación | `mobile/lib/config.dart` | Solo contiene la URL del backend y la clave pública de Supabase |

La clave secreta de Supabase solo existe en el `.env` del backend y en las variables de entorno de Render. El token de cada dispositivo se entrega una sola vez al agregar el vehículo desde la app; la base de datos guarda únicamente su hash SHA-256.

## Puesta en marcha

### 1. Base de datos

En el editor SQL de Supabase, ejecutar los scripts de `database/` en orden, de `001_esquema.sql` a `007_version_beta.sql`.

### 2. Backend

```
cd backend
npm install
cp .env.example .env      # completar SUPABASE_URL y SUPABASE_KEY
npm start
npm test
```

En Render: servicio web con raíz `backend`, comando de compilación `npm install`, comando de inicio `npm start` y las variables de `.env.example`.

### 3. Firmware del ESP32-C3

```
cd esp32/dashguard_energia
idf.py set-target esp32c3
idf.py build
idf.py -p COM5 flash monitor
```

Al primer encendido el ESP calibra el sensor: el dispositivo debe estar quieto.

### 4. Raspberry Pi

1. Habilitar en `raspi-config` el puerto serie (sin consola serie), el bus I²C y la cámara.
2. Instalar dependencias: `sudo apt install python3-picamera2 python3-opencv python3-serial python3-smbus python3-gpiozero ffmpeg`.
3. Copiar el contenido de `raspberryfiles` a `~/dashguard/app` y los modelos ONNX de YuNet y SFace a `~/dashguard/modelos`.
4. Guardar en `~/dashguard/config/dispositivo.json` la configuración que entrega la app al agregar el vehículo.
5. Instalar el servicio:

```
mkdir -p ~/.config/systemd/user
cp ~/dashguard/app/dashguard.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now dashguard
sudo loginctl enable-linger $USER
```

Pruebas: `cd ~/dashguard/app && python3 -m unittest discover -s pruebas -t .`

### 5. Aplicación

```
cd mobile
flutter pub get
flutter analyze
flutter run
```

## API

Todas las rutas usan HTTPS. Las rutas `/dispositivo` requieren el token del dispositivo y las rutas `/api` requieren el token de sesión de Supabase Auth, ambos en la cabecera `Authorization: Bearer`.

| Método y ruta | Uso |
|---|---|
| `POST /dispositivo/registros` | Lote de hasta 100 registros: inicio y fin de recorrido, puntos, verificaciones, alertas, evidencias y rostros |
| `PUT /dispositivo/evidencias/:id` | Archivo JPEG o MP4 con su hash SHA-256 |
| `GET /dispositivo/estado` | Límite, zona, conductores y comandos pendientes; el dispositivo reporta batería y límite aplicado |
| `GET /dispositivo/rostros` | Descriptores de los conductores autorizados |
| `GET /api/dispositivos` | Vehículos con ubicación, batería, kilometraje y límite aplicado |
| `POST /api/dispositivos` | Alta de un vehículo; devuelve su configuración |
| `PATCH /api/dispositivos/:id` | Límite de velocidad y zona permitida |
| `GET /api/sesiones` | Recorridos paginados, con filtro `desde` y `antes` |
| `GET /api/sesiones/:id` | Recorrido con sus puntos |
| `GET /api/alertas`, `GET /api/alertas/pendientes`, `PATCH /api/alertas/:id` | Alertas y su lectura |
| `POST /api/comandos`, `GET /api/comandos/:id` | Solicitud y estado de una foto, un video o un registro de rostro |
| `GET /api/evidencias`, `GET /api/evidencias/:id/url` | Evidencias y enlace temporal al archivo |
| `GET`, `POST`, `PATCH`, `DELETE /api/conductores` | Conductores; el alta requiere el consentimiento del conductor |

## Pruebas

| Componente | Comando | Pruebas |
|---|---|---|
| Backend | `cd backend && npm test` | 18 |
| Dispositivo | `cd raspberryfiles && python3 -m unittest discover -s pruebas -t .` | 79 |
