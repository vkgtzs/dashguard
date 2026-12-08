import threading
import time
from contextlib import contextmanager

candado = threading.Lock()

RESOLUCION_FOTO = (1296, 972)
RESOLUCION_ANALISIS = (640, 480)
RESOLUCION_VIDEO = (1280, 720)
CUADROS_VIDEO = 15
BITRATE_VIDEO = 2_000_000
SEGUNDOS_VIDEO = 10
ESPERA_EXPOSICION_S = 1.5
GIRAR_180 = True  # la camara va de cabeza en la carcasa

# Tiempo maximo de cada operacion: si la camara deja de entregar imagen,
# libcamera se queda esperando y la captura no terminaria nunca.
LIMITE_FOTO_S = 20
LIMITE_VIDEO_EXTRA_S = 20
LIMITE_CUADRO_S = 5
LIMITE_CIERRE_S = 5

PIN_LED = 26
_led = None


def _indicador():
    global _led
    if _led is None:
        try:
            from gpiozero import LED
            _led = LED(PIN_LED)
        except Exception as error:
            print("LED indicador no disponible:", error, flush=True)
            _led = False
    return _led or None


class CamaraSinRespuesta(RuntimeError):
    pass


def _apagar_led():
    led = _indicador()
    if led:
        led.off()


def con_limite(funcion, segundos):
    resultado = {}

    def trabajo():
        try:
            resultado["valor"] = funcion()
        except BaseException as error:
            resultado["error"] = error

    hilo = threading.Thread(target=trabajo, daemon=True)
    hilo.start()
    hilo.join(segundos)
    if hilo.is_alive():
        _apagar_led()
        raise CamaraSinRespuesta(f"la camara no respondio en {segundos:g} s")
    if "error" in resultado:
        raise resultado["error"]
    return resultado.get("valor")


def _cerrar(camara):
    try:
        con_limite(camara.close, LIMITE_CIERRE_S)
    except Exception as error:
        print("No se pudo cerrar la camara:", error, flush=True)


@contextmanager
def _camara_en_uso():
    led = _indicador()
    if led:
        led.on()
    try:
        yield
    finally:
        if led:
            led.off()


def _orientacion():
    from libcamera import Transform

    return Transform(hflip=GIRAR_180, vflip=GIRAR_180)


def tomar_foto(ruta, limite=LIMITE_FOTO_S):
    con_limite(lambda: _tomar_foto(ruta), limite)


def _tomar_foto(ruta):
    from picamera2 import Picamera2

    with candado, _camara_en_uso():
        camara = Picamera2()
        try:
            camara.configure(camara.create_still_configuration(main={"size": RESOLUCION_FOTO},
                                                             transform=_orientacion()))
            camara.options["quality"] = 85
            camara.start()
            time.sleep(ESPERA_EXPOSICION_S)
            camara.capture_file(str(ruta))
            camara.stop()
        finally:
            camara.close()


def grabar_video(ruta, segundos=SEGUNDOS_VIDEO, limite=None):
    con_limite(lambda: _grabar_video(ruta, segundos), limite or segundos + LIMITE_VIDEO_EXTRA_S)


def _grabar_video(ruta, segundos):
    from picamera2 import Picamera2
    from picamera2.encoders import H264Encoder
    from picamera2.outputs import FfmpegOutput

    with candado, _camara_en_uso():
        camara = Picamera2()
        try:
            camara.configure(camara.create_video_configuration(
                main={"size": RESOLUCION_VIDEO},
                controls={"FrameRate": CUADROS_VIDEO},
                transform=_orientacion()))
            camara.start_recording(H264Encoder(bitrate=BITRATE_VIDEO), FfmpegOutput(str(ruta)))
            time.sleep(segundos)
            camara.stop_recording()
        finally:
            camara.close()


@contextmanager
def cuadros(tamano=RESOLUCION_ANALISIS):
    from picamera2 import Picamera2

    with candado, _camara_en_uso():
        camara = Picamera2()
        try:
            camara.configure(camara.create_preview_configuration(
                main={"size": tamano, "format": "RGB888"},
                transform=_orientacion()))
            camara.start()
            time.sleep(ESPERA_EXPOSICION_S)
            yield lambda: con_limite(lambda: camara.capture_array("main"), LIMITE_CUADRO_S)
            con_limite(camara.stop, LIMITE_CIERRE_S)
        finally:
            _cerrar(camara)
