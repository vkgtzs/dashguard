class Bateria {
  const Bateria({required this.porcentaje, required this.cargando, this.fecha});

  final int porcentaje;
  final bool cargando;
  final DateTime? fecha;

  factory Bateria.fromJson(Map<String, dynamic> j) => Bateria(
        porcentaje: (j['porcentaje'] as num).toInt(),
        cargando: j['cargando'] as bool? ?? false,
        fecha: _fecha(j['fecha']),
      );
}

class Zona {
  const Zona({required this.latitud, required this.longitud, required this.radioM});

  final double latitud;
  final double longitud;
  final int radioM;

  factory Zona.fromJson(Map<String, dynamic> j) => Zona(
        latitud: (j['latitud'] as num).toDouble(),
        longitud: (j['longitud'] as num).toDouble(),
        radioM: (j['radio_m'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {'latitud': latitud, 'longitud': longitud, 'radio_m': radioM};
}

class Dispositivo {
  const Dispositivo({
    required this.id,
    required this.nombre,
    required this.limiteVelocidadKmh,
    this.vistoEn,
    this.ultimaPosicion,
    this.enRecorrido = false,
    this.recorridos = 0,
    this.distanciaTotalM = 0,
    this.bateria,
    this.zona,
    this.limiteAplicadoKmh,
    this.limiteAplicadoEn,
  });

  final String id;
  final String nombre;
  final int limiteVelocidadKmh;

  // limite que el dispositivo confirmo haber aplicado (RF-02)
  final int? limiteAplicadoKmh;
  final DateTime? limiteAplicadoEn;
  final DateTime? vistoEn;

  final Punto? ultimaPosicion;

  final bool enRecorrido;
  final int recorridos;

  final double distanciaTotalM;

  final Bateria? bateria;

  final Zona? zona;

  Dispositivo conLimite(int limite) => _copia(limite, zona);

  Dispositivo conZona(Zona? nueva) => _copia(limiteVelocidadKmh, nueva);

  Dispositivo _copia(int limite, Zona? nuevaZona) => Dispositivo(
        id: id,
        nombre: nombre,
        limiteVelocidadKmh: limite,
        zona: nuevaZona,
        vistoEn: vistoEn,
        ultimaPosicion: ultimaPosicion,
        enRecorrido: enRecorrido,
        recorridos: recorridos,
        distanciaTotalM: distanciaTotalM,
        bateria: bateria,
        limiteAplicadoKmh: limiteAplicadoKmh,
        limiteAplicadoEn: limiteAplicadoEn,
      );

  factory Dispositivo.fromJson(Map<String, dynamic> j) => Dispositivo(
        id: j['id'] as String,
        nombre: j['nombre'] as String,
        limiteVelocidadKmh: (j['limite_velocidad_kmh'] as num).toInt(),
        vistoEn: _fecha(j['visto_en']),
        ultimaPosicion: j['ultima_posicion'] == null
            ? null
            : Punto.fromJson(j['ultima_posicion'] as Map<String, dynamic>),
        enRecorrido: j['en_recorrido'] as bool? ?? false,
        recorridos: (j['recorridos'] as num?)?.toInt() ?? 0,
        distanciaTotalM: (j['distancia_total_m'] as num?)?.toDouble() ?? 0,
        bateria: j['bateria'] == null ? null : Bateria.fromJson(j['bateria'] as Map<String, dynamic>),
        zona: j['zona'] == null ? null : Zona.fromJson(j['zona'] as Map<String, dynamic>),
        limiteAplicadoKmh: (j['limite_aplicado_kmh'] as num?)?.toInt(),
        limiteAplicadoEn: _fecha(j['limite_aplicado_en']),
      );
}

class Sesion {
  const Sesion({
    required this.id,
    required this.dispositivoId,
    required this.inicio,
    this.fin,
    this.verificacion,
    this.distanciaM,
    this.conductor,
    this.valido,
    this.parcial,
  });

  final String id;
  final String dispositivoId;
  final DateTime inicio;
  final DateTime? fin;

  final String? verificacion;
  final double? distanciaM;

  final String? conductor;

  final bool? valido;

  // la distancia excluye tramos sin senal (RF-16)
  final bool? parcial;

  factory Sesion.fromJson(Map<String, dynamic> j) => Sesion(
        id: j['id'] as String,
        dispositivoId: j['dispositivo_id'] as String,
        inicio: DateTime.parse(j['inicio'] as String),
        fin: _fecha(j['fin']),
        verificacion: j['verificacion'] as String?,
        distanciaM: (j['distancia_m'] as num?)?.toDouble(),
        conductor: (j['conductores'] as Map<String, dynamic>?)?['nombre'] as String?,
        valido: j['valido'] as bool?,
        parcial: j['distancia_parcial'] as bool?,
      );
}

class Punto {
  const Punto({
    required this.fecha,
    required this.latitud,
    required this.longitud,
    this.velocidadKmh,
  });

  final DateTime fecha;
  final double latitud;
  final double longitud;
  final double? velocidadKmh;

  factory Punto.fromJson(Map<String, dynamic> j) => Punto(
        fecha: DateTime.parse(j['fecha'] as String),
        latitud: (j['latitud'] as num).toDouble(),
        longitud: (j['longitud'] as num).toDouble(),
        velocidadKmh: (j['velocidad_kmh'] as num?)?.toDouble(),
      );
}

DateTime? _fecha(Object? valor) => valor == null ? null : DateTime.parse(valor as String);

class Alerta {
  const Alerta({
    required this.id,
    required this.dispositivoId,
    required this.tipo,
    required this.fecha,
    required this.leida,
    this.sesionId,
    this.latitud,
    this.longitud,
    this.detalle = const {},
  });

  final String id;
  final String dispositivoId;

  final String tipo;
  final DateTime fecha;
  final bool leida;
  final String? sesionId;
  final double? latitud;
  final double? longitud;

  final Map<String, dynamic> detalle;

  factory Alerta.fromJson(Map<String, dynamic> j) => Alerta(
        id: j['id'] as String,
        dispositivoId: j['dispositivo_id'] as String,
        tipo: j['tipo'] as String,
        fecha: DateTime.parse(j['fecha'] as String),
        leida: j['leida'] as bool? ?? false,
        sesionId: j['sesion_id'] as String?,
        latitud: (j['latitud'] as num?)?.toDouble(),
        longitud: (j['longitud'] as num?)?.toDouble(),
        detalle: j['detalle'] as Map<String, dynamic>? ?? const {},
      );
}

class Comando {
  const Comando({required this.id, required this.tipo, required this.estado, this.error});

  final String id;

  final String tipo;

  final String estado;
  final String? error;

  factory Comando.fromJson(Map<String, dynamic> j) => Comando(
        id: j['id'] as String,
        tipo: j['tipo'] as String,
        estado: j['estado'] as String,
        error: j['error'] as String?,
      );
}

class Evidencia {
  const Evidencia({
    required this.id,
    required this.tipo,
    required this.fecha,
    this.dispositivoId,
    this.latitud,
    this.longitud,
    this.bytes,
  });

  final String id;

  final String tipo;
  final DateTime fecha;
  final String? dispositivoId;
  final double? latitud;
  final double? longitud;
  final int? bytes;

  factory Evidencia.fromJson(Map<String, dynamic> j) => Evidencia(
        id: j['id'] as String,
        tipo: j['tipo'] as String,
        fecha: DateTime.parse(j['fecha'] as String),
        dispositivoId: j['dispositivo_id'] as String?,
        latitud: (j['latitud'] as num?)?.toDouble(),
        longitud: (j['longitud'] as num?)?.toDouble(),
        bytes: (j['bytes'] as num?)?.toInt(),
      );
}

class Conductor {
  const Conductor({
    required this.id,
    required this.nombre,
    required this.activo,
    required this.rostroRegistrado,
    this.rostroActualizado,
  });

  final String id;
  final String nombre;

  final bool activo;
  final bool rostroRegistrado;
  final DateTime? rostroActualizado;

  factory Conductor.fromJson(Map<String, dynamic> j) => Conductor(
        id: j['id'] as String,
        nombre: j['nombre'] as String,
        activo: j['activo'] as bool? ?? true,
        rostroRegistrado: j['rostro_registrado'] as bool? ?? false,
        rostroActualizado: _fecha(j['rostro_actualizado']),
      );
}

typedef Pagina<T> = ({List<T> elementos, bool hayMas});
