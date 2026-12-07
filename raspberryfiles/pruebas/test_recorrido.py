import json
import tempfile
import unittest
from pathlib import Path

import almacen
import dashguard

METRO = 1 / 111195


def lectura(latitud, velocidad, satelites=8, hdop=1.0, longitud=-117.0):
    return dict(valido=True, latitud=latitud, longitud=longitud, velocidad_kmh=velocidad,
                satelites=satelites, hdop=hdop)


class PruebasRecorrido(unittest.TestCase):
    def setUp(self):
        self.carpeta = tempfile.TemporaryDirectory()
        self.db = almacen.abrir(Path(self.carpeta.name) / "d.sqlite3")
        self.recorrido = dashguard.Recorrido(self.db)
        self.recorrido.iniciar()

    def tearDown(self):
        self.db.close()
        self.carpeta.cleanup()

    def cierre(self):
        self.recorrido.terminar()
        fila = self.db.execute("select datos_json from cola where tipo='sesion_fin'").fetchone()
        return json.loads(fila[0])

    def puntos(self):
        return self.db.execute("select count(*) from cola where tipo='punto'").fetchone()[0]

    def test_viaje_real_es_valido(self):
        for i in range(360):
            t = i * 0.5
            self.recorrido.registrar(lectura(32.5 + 10 * t * METRO, 36.0), t)
        datos = self.cierre()
        self.assertTrue(datos["valido"])
        self.assertAlmostEqual(datos["distancia_m"], 1795, delta=60)

    def test_en_casa_con_salto_del_gps_no_es_valido(self):
        lecturas = [lectura(32.5, 0.5)] * 20 + [lectura(32.5 + 170 * METRO, 25.0)] + [lectura(32.5, 0.8)] * 40
        for i, l in enumerate(lecturas):
            self.recorrido.registrar(l, i * 0.5)
        datos = self.cierre()
        self.assertFalse(datos["valido"])
        self.assertLess(datos["distancia_m"], 20)

    def test_poca_senal_no_guarda_puntos_ni_distancia(self):
        for i in range(200):
            self.recorrido.registrar(lectura(32.5 + i * 5 * METRO, 36.0, satelites=4), i * 0.5)
        self.assertEqual(self.puntos(), 0)
        self.assertEqual(self.cierre()["distancia_m"], 0)

    def test_tres_saltos_seguidos_reinician_la_posicion(self):
        self.recorrido.registrar(lectura(32.5, 20.0), 0)
        for i in range(1, 6):
            self.recorrido.registrar(lectura(32.5 + 2000 * METRO, 20.0), i * 5)
        self.assertEqual(self.puntos(), 1 + 3)
        self.assertLess(self.recorrido.distancia_m, 1)

    def test_tramo_sin_senal_no_se_une_y_marca_distancia_parcial(self):
        for i in range(20):
            self.recorrido.registrar(lectura(32.5 + 10 * i * 0.5 * METRO, 36.0), i * 0.5)
        antes = self.recorrido.distancia_m
        for i in range(20, 140):   # 60 s sin senal
            self.recorrido.registrar(dict(valido=False), i * 0.5)
        lejos = 32.5 + 10 * 70 * METRO
        for i in range(140, 160):
            self.recorrido.registrar(lectura(lejos + 10 * (i - 140) * 0.5 * METRO, 36.0), i * 0.5)
        datos = self.cierre()
        self.assertTrue(datos["parcial"])
        self.assertLess(datos["distancia_m"] - antes, 150)   # no se suman los ~600 m del hueco

    def test_recorrido_continuo_no_es_parcial(self):
        for i in range(100):
            self.recorrido.registrar(lectura(32.5 + 10 * i * 0.5 * METRO, 36.0), i * 0.5)
        self.assertFalse(self.cierre()["parcial"])

    def test_cierre_tras_apagon_conserva_la_calificacion(self):
        for i in range(360):
            t = i * 0.5
            self.recorrido.registrar(lectura(32.5 + 10 * t * METRO, 36.0), t)
        recuperado = dashguard.Recorrido(self.db)
        self.assertIsNone(recuperado.id)
        fila = self.db.execute("select datos_json from cola where tipo='sesion_fin'").fetchone()
        self.assertTrue(json.loads(fila[0])["valido"])


class PruebasVelocidadConfiable(unittest.TestCase):
    def test_solo_con_buena_senal(self):
        self.assertEqual(dashguard.velocidad_confiable(lectura(32.5, 9.0)), 9.0)
        self.assertIsNone(dashguard.velocidad_confiable(lectura(32.5, 9.0, satelites=4)))
        self.assertIsNone(dashguard.velocidad_confiable(lectura(32.5, 9.0, hdop=4.0)))
        self.assertIsNone(dashguard.velocidad_confiable(dict(valido=False)))

    def test_deriva_en_casa_no_inicia_recorrido(self):
        from imu import DetectorMovimiento
        d = DetectorMovimiento(velocidad_min_kmh=dashguard.VELOCIDAD_MOVIMIENTO_KMH, segundos_inicio=3)
        quieto = dict(imu_valida=True, movimiento=False)
        eventos = [d.actualizar(quieto, dashguard.velocidad_confiable(lectura(32.5, 6.5)), t * 0.5)
                   for t in range(20)]
        self.assertNotIn("inicio", eventos)


if __name__ == "__main__":
    unittest.main()


class PruebasSenalBuena(unittest.TestCase):
    def test_posicion_estacionado_solo_con_buena_senal(self):
        from dashguard import senal_buena
        base = dict(valido=True, latitud=32.5, longitud=-117.0, satelites=7, hdop=1.2, velocidad_kmh=None)
        self.assertTrue(senal_buena(base))
        self.assertFalse(senal_buena({**base, "satelites": 3}))
        self.assertFalse(senal_buena({**base, "hdop": 5}))
        self.assertFalse(senal_buena({**base, "valido": False, "satelites": None, "hdop": None}))
