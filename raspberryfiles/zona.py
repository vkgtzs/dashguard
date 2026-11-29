from gps import distancia_m

LECTURAS_FUERA = 3
MARGEN_REGRESO_M = 200  # para que no rebote si va por el borde


class VigilanteZona:
    def __init__(self, lecturas=LECTURAS_FUERA, margen_m=MARGEN_REGRESO_M):
        self.lecturas = lecturas
        self.margen_m = margen_m
        self._zona = None
        self._fuera_seguidas = 0
        self._avisado = False

    def actualizar(self, zona, latitud, longitud):
        if zona != self._zona:
            self._zona, self._fuera_seguidas, self._avisado = zona, 0, False
        if not zona:
            return None
        distancia = distancia_m(zona["latitud"], zona["longitud"], latitud, longitud)
        if distancia <= zona["radio_m"] - self.margen_m:
            self._fuera_seguidas, self._avisado = 0, False
            return None
        if distancia <= zona["radio_m"]:
            self._fuera_seguidas = 0
            return None
        self._fuera_seguidas += 1
        if self._fuera_seguidas >= self.lecturas and not self._avisado:
            self._avisado = True
            return distancia
        return None
