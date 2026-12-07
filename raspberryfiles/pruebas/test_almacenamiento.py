import tempfile
import unittest
from collections import namedtuple
from pathlib import Path

import almacen

Uso = namedtuple("Uso", "total used free")


class PruebasAlmacenamiento(unittest.TestCase):
    def setUp(self):
        self.carpeta = tempfile.TemporaryDirectory()
        self.base = Path(self.carpeta.name)
        self.db = almacen.abrir(self.base / "d.sqlite3")

    def tearDown(self):
        self.db.close()
        self.carpeta.cleanup()

    def evidencia(self, nombre, confirmada):
        ruta = self.base / nombre
        ruta.write_bytes(b"x" * 100)
        almacen.encolar_evidencia(self.db, ruta, "foto", {})
        if confirmada:
            fila = self.db.execute("SELECT id FROM archivos WHERE ruta=?", (str(ruta),)).fetchone()
            almacen.confirmar_archivo(self.db, fila["id"])
        return ruta

    def espacio(self, base_libre):
        # cada archivo borrado libera 1 GB en la simulacion
        def medir(_):
            borrados = sum(1 for r in self.rutas if not r.exists())
            return Uso(128, 0, base_libre + borrados * 1024 ** 3)
        return medir

    def test_con_reserva_no_borra_nada(self):
        self.rutas = [self.evidencia("a.jpg", True)]
        self.assertTrue(almacen.liberar_espacio(self.db, self.base, espacio=self.espacio(3 * 1024 ** 3)))
        self.assertTrue(self.rutas[0].exists())

    def test_borra_las_confirmadas_mas_antiguas_hasta_la_reserva(self):
        self.rutas = [self.evidencia(n, True) for n in ("a.jpg", "b.jpg", "c.jpg")]
        libre = int(0.5 * 1024 ** 3)
        self.assertTrue(almacen.liberar_espacio(self.db, self.base, espacio=self.espacio(libre)))
        self.assertEqual([r.exists() for r in self.rutas], [False, False, True])

    def test_nunca_borra_evidencias_sin_subir(self):
        self.rutas = [self.evidencia("pendiente.jpg", False)]
        self.assertFalse(almacen.liberar_espacio(self.db, self.base, espacio=self.espacio(0)))
        self.assertTrue(self.rutas[0].exists())
