// Funciones para mostrar fechas, distancias y resultados de verificacion

import 'package:material_ui/material_ui.dart';

import 'modelos.dart';

String _dos(int n) => n.toString().padLeft(2, '0');

/// 14/11/2026 08:05
String fechaHora(DateTime fecha) {
  final f = fecha.toLocal();
  return '${_dos(f.day)}/${_dos(f.month)}/${f.year} ${_dos(f.hour)}:${_dos(f.minute)}';
}

/// 08:05:30
String hora(DateTime fecha) {
  final f = fecha.toLocal();
  return '${_dos(f.hour)}:${_dos(f.minute)}:${_dos(f.second)}';
}

String distancia(double? metros) {
  if (metros == null) return 'distancia no disponible';
  return metros < 1000 ? '${metros.round()} m' : '${(metros / 1000).toStringAsFixed(1)} km';
}

String velocidad(double? kmh) => kmh == null ? 'velocidad no disponible' : '${kmh.round()} km/h';

String haceCuanto(DateTime? fecha) {
  if (fecha == null) return 'nunca se ha conectado';
  final d = DateTime.now().difference(fecha);
  if (d.inMinutes < 1) return 'hace un momento';
  if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
  if (d.inHours < 24) return 'hace ${d.inHours} h';
  return 'hace ${d.inDays} d';
}

/// La Pi consulta el servidor cada 10 s mientras esta encendida y con internet,
/// asi que si no se ha comunicado en un minuto esta apagada o sin conexion
String estadoConexion(DateTime? vistoEn) {
  if (vistoEn == null) return 'Nunca se ha conectado';
  if (DateTime.now().difference(vistoEn).inSeconds < 60) return 'En línea';
  return 'Sin conexión desde ${haceCuanto(vistoEn)}';
}

String textoVerificacion(String? verificacion) => switch (verificacion) {
      'autorizado' => 'Conductor autorizado',
      'no_reconocido' => 'Conductor no reconocido',
      'no_concluyente' => 'Verificación no concluyente',
      _ => 'Sin verificación',
    };

IconData iconoVerificacion(String? verificacion) => switch (verificacion) {
      'autorizado' => Icons.verified_user_outlined,
      'no_reconocido' => Icons.gpp_bad_outlined,
      'no_concluyente' => Icons.gpp_maybe_outlined,
      _ => Icons.help_outline,
    };

Color colorVerificacion(String? verificacion) => switch (verificacion) {
      'autorizado' => const Color(0xFF00753F),
      'no_reconocido' => const Color(0xFFB3261E),
      'no_concluyente' => const Color(0xFFC96816),
      _ => const Color(0xFF757575),
    };

String textoAlerta(String tipo) => switch (tipo) {
      'conductor_no_reconocido' => 'Conductor no reconocido',
      'verificacion_no_concluyente' => 'Verificación no concluyente',
      'exceso_velocidad' => 'Exceso de velocidad',
      'bateria_baja' => 'Batería baja',
      'fuera_de_zona' => 'Salió de la zona permitida',
      _ => 'Alerta',
    };

IconData iconoAlerta(String tipo) => switch (tipo) {
      'conductor_no_reconocido' => Icons.gpp_bad_outlined,
      'verificacion_no_concluyente' => Icons.gpp_maybe_outlined,
      'exceso_velocidad' => Icons.speed,
      'bateria_baja' => Icons.battery_alert,
      'fuera_de_zona' => Icons.wrong_location_outlined,
      _ => Icons.warning_amber_outlined,
    };

Color colorAlerta(String tipo) => switch (tipo) {
      'conductor_no_reconocido' => const Color(0xFFB3261E),
      'verificacion_no_concluyente' => const Color(0xFFC96816),
      'exceso_velocidad' => const Color(0xFFC96816),
      'bateria_baja' => const Color(0xFFC96816),
      'fuera_de_zona' => const Color(0xFFB3261E),
      _ => const Color(0xFF757575),
    };

String textoEvidencia(String tipo) => tipo == 'video' ? 'Video' : 'Foto';

IconData iconoEvidencia(String tipo) =>
    tipo == 'video' ? Icons.videocam_outlined : Icons.photo_outlined;

String tamano(int? bytes) {
  if (bytes == null) return '';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String coordenadas(double latitud, double longitud) =>
    '${latitud.toStringAsFixed(5)}, ${longitud.toStringAsFixed(5)}';

/// Batería 57 % · cargando
String textoBateria(Bateria? b) {
  if (b == null) return 'Batería sin datos';
  return 'Batería ${b.porcentaje} %${b.cargando ? ' · cargando' : ''}';
}

IconData iconoBateria(Bateria? b) {
  if (b == null) return Icons.battery_unknown;
  if (b.cargando) return Icons.battery_charging_full;
  if (b.porcentaje <= 20) return Icons.battery_alert;
  return b.porcentaje >= 60 ? Icons.battery_full : Icons.battery_4_bar;
}

/// Rojo solo cuando esta baja y sin cargador; si no, gris
Color colorBateria(Bateria? b) =>
    b != null && !b.cargando && b.porcentaje <= 20 ? const Color(0xFFB3261E) : const Color(0xFF757575);
