# Ejecutar desde raspberryfiles/:  python -m unittest discover -s pruebas -t .
import unittest

from zona import VigilanteZona

# Centro de Tijuana y radio de 10 km. 0.01 grados de latitud son ~1.1 km.
ZONA = dict(latitud=32.5149, longitud=-117.0382, radio_m=10000)
DENTRO = (32.52, -117.03)
BORDE = (32.5149 + 0.088, -117.0382)   # ~9.8 km: dentro, en el margen
FUERA = (32.5149 + 0.12, -117.0382)    # ~13 km


class PruebasZona(unittest.TestCase):
    def setUp(self):
        self.v = VigilanteZona(lecturas=3, margen_m=500)

    def leer(self, posicion, veces=1, zona=ZONA):
        return [self.v.actualizar(zona, *posicion) for _ in range(veces)][-1]

    def test_sin_zona_no_avisa(self):
        self.assertIsNone(self.leer(FUERA, veces=5, zona=None))

    def test_dentro_no_avisa(self):
        self.assertIsNone(self.leer(DENTRO, veces=5))

    def test_avisa_una_vez_tras_lecturas_seguidas_fuera(self):
        self.assertIsNone(self.leer(FUERA, veces=2))
        distancia = self.leer(FUERA)
        self.assertGreater(distancia, 10000)
        self.assertIsNone(self.leer(FUERA, veces=5))

    def test_una_lectura_dentro_reinicia_la_cuenta(self):
        self.leer(FUERA, veces=2)
        self.leer(DENTRO)
        self.assertIsNone(self.leer(FUERA, veces=2))

    def test_rearma_solo_al_regresar_con_margen(self):
        self.leer(FUERA, veces=3)
        self.leer(BORDE)                      # en el borde: no rearma
        self.assertIsNone(self.leer(FUERA, veces=3))
        self.leer(DENTRO)                     # bien adentro: rearma
        self.assertIsNotNone(self.leer(FUERA, veces=3))

    def test_cambiar_la_zona_reinicia(self):
        self.leer(FUERA, veces=3)
        mas_grande = dict(ZONA, radio_m=50000)
        self.assertIsNone(self.leer(FUERA, veces=3, zona=mas_grande))
        self.assertIsNotNone(self.leer(FUERA, veces=3))
