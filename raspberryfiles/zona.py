"""Zona permitida (geocerca circular): alerta cuando el vehiculo sale de ella.

La zona la define el supervisor en la app como un centro y un radio; la Raspberry
la descarga del backend junto con el limite de velocidad.
"""
from gps import distancia_m

LECTURAS_FUERA = 3  # lecturas seguidas fuera antes de avisar, para no reaccionar a un salto del GPS
MARGEN_REGRESO_M = 200  # debe volver a entrar este margen para rearmar la alerta


class VigilanteZona:
    """actualizar() devuelve la distancia al centro cuando corresponde avisar; si no, None.

    Avisa una sola vez por salida. Al volver a entrar (con margen) se rearma.
    """

    def __init__(self, lecturas=LECTURAS_FUERA, margen_m=MARGEN_REGRESO_M):
        self.lecturas = lecturas
        self.margen_m = margen_m
        self._zona = None
        self._fuera_seguidas = 0
        self._avisado = False

    def actualizar(self, zona, latitud, longitud):
        if zona != self._zona:  # zona nueva, cambiada o quitada: empieza de cero
            self._zona, self._fuera_seguidas, self._avisado = zona, 0, False
        if not zona:
            return None
        distancia = distancia_m(zona["latitud"], zona["longitud"], latitud, longitud)
        if distancia <= zona["radio_m"] - self.margen_m:
            self._fuera_seguidas, self._avisado = 0, False
            return None
        if distancia <= zona["radio_m"]:  # dentro, cerca del borde: no cuenta ni rearma
            self._fuera_seguidas = 0
            return None
        self._fuera_seguidas += 1
        if self._fuera_seguidas >= self.lecturas and not self._avisado:
            self._avisado = True
            return distancia
        return None
