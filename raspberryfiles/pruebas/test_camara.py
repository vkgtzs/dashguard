import threading
import time
import unittest
from unittest import mock

import camara


class LedFalso:
    def __init__(self):
        self.encendido = False

    def on(self):
        self.encendido = True

    def off(self):
        self.encendido = False


class PruebasLimiteCamara(unittest.TestCase):
    def setUp(self):
        self.led = LedFalso()
        parche = mock.patch.object(camara, "_indicador", return_value=self.led)
        parche.start()
        self.addCleanup(parche.stop)

    def test_operacion_normal_devuelve_su_valor(self):
        self.assertEqual(camara.con_limite(lambda: 42, 1), 42)

    def test_error_de_la_camara_se_propaga(self):
        def falla():
            raise OSError("sin sensor")
        with self.assertRaises(OSError):
            camara.con_limite(falla, 1)

    def test_camara_sin_respuesta_falla_y_apaga_el_led(self):
        bloqueo = threading.Event()

        def colgada():
            with camara._camara_en_uso():
                bloqueo.wait(5)

        inicio = time.monotonic()
        with self.assertRaises(camara.CamaraSinRespuesta):
            camara.con_limite(colgada, 0.2)
        self.assertLess(time.monotonic() - inicio, 1)
        self.assertFalse(self.led.encendido)
        bloqueo.set()

    def test_foto_colgada_no_bloquea_el_servicio(self):
        with mock.patch.object(camara, "_tomar_foto", lambda ruta: time.sleep(5)):
            with self.assertRaises(camara.CamaraSinRespuesta):
                camara.tomar_foto("x.jpg", limite=0.2)

    def test_video_usa_su_duracion_mas_margen(self):
        llamadas = []
        with mock.patch.object(camara, "con_limite", lambda f, s: llamadas.append(s)):
            camara.grabar_video("x.mp4", segundos=10)
        self.assertEqual(llamadas, [10 + camara.LIMITE_VIDEO_EXTRA_S])


if __name__ == "__main__":
    unittest.main()
