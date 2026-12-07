# Confirmacion del exceso de velocidad (RF-06): tres lecturas GPS distintas y validas,
# todas sobre el limite, que cubran al menos dos segundos.
DURACION_MINIMA_S = 1.8   # tres lecturas a 1 Hz cubren 2 s; se tolera el redondeo del reloj


class DetectorExceso:
    def __init__(self, lecturas_necesarias=3, duracion_minima_s=DURACION_MINIMA_S):
        self.lecturas_necesarias = lecturas_necesarias
        self.duracion_minima_s = duracion_minima_s
        self._seguidas = 0
        self._primera = None
        self._ultima = None
        self._avisado = False
        self.maxima_kmh = None

    def _reiniciar(self):
        self._seguidas = 0
        self._primera = None
        self._avisado = False
        self.maxima_kmh = None

    def actualizar(self, velocidad_kmh, limite_kmh, marca=None, valida=True):
        """marca: instante de la lectura GPS; la misma lectura no se cuenta dos veces.
        valida: False cuando la senal no tiene calidad suficiente, lo que interrumpe la secuencia."""
        if velocidad_kmh is None:
            return False
        if marca is not None:
            if marca == self._ultima:
                return False
            self._ultima = marca
        if not valida or velocidad_kmh <= limite_kmh:
            self._reiniciar()
            return False
        self._seguidas += 1
        if self._primera is None:
            self._primera = marca
        self.maxima_kmh = max(velocidad_kmh, self.maxima_kmh or 0)
        cubre = marca is None or self._primera is None or marca - self._primera >= self.duracion_minima_s
        if self._seguidas >= self.lecturas_necesarias and cubre and not self._avisado:
            self._avisado = True
            return True
        return False
