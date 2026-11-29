import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show Distance, LatLng;
import 'package:material_ui/material_ui.dart';

import '../datos.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import 'comunes.dart';

const _centroInicial = LatLng(32.5149, -117.0382);
const _radioMinimoKm = 0.5;
const _radioMaximoKm = 100.0;

List<LatLng> puntosCirculo(LatLng centro, double radioM, {int lados = 72}) {
  const distancia = Distance();
  return [for (var i = 0; i < lados; i++) distancia.offset(centro, radioM, 360 * i / lados)];
}

// el PolygonLayer no se veia, se dibuja a mano como la ruta
Widget capaZona(LatLng centro, double radioM, Color color) =>
    _CapaZona(puntos: puntosCirculo(centro, radioM), color: color);

class _CapaZona extends StatelessWidget {
  const _CapaZona({required this.puntos, required this.color});

  final List<LatLng> puntos;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final camara = MapCamera.of(context);
    return IgnorePointer(
      child: SizedBox.expand(
        child: CustomPaint(painter: _PintorZona(camara: camara, puntos: puntos, color: color)),
      ),
    );
  }
}

class _PintorZona extends CustomPainter {
  _PintorZona({required this.camara, required this.puntos, required this.color});

  final MapCamera camara;
  final List<LatLng> puntos;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (puntos.length < 3) return;
    final inicio = camara.latLngToScreenOffset(puntos.first);
    final contorno = Path()..moveTo(inicio.dx, inicio.dy);
    for (final punto in puntos.skip(1)) {
      final p = camara.latLngToScreenOffset(punto);
      contorno.lineTo(p.dx, p.dy);
    }
    contorno.close();
    canvas.drawPath(contorno, Paint()..color = color.withValues(alpha: 0.15));
    canvas.drawPath(
      contorno,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_PintorZona anterior) =>
      anterior.camara != camara || anterior.puntos != puntos || anterior.color != color;
}

class PantallaZona extends StatefulWidget {
  const PantallaZona({super.key, required this.dispositivo});

  final Dispositivo dispositivo;

  @override
  State<PantallaZona> createState() => _PantallaZonaState();
}

class _PantallaZonaState extends State<PantallaZona> {
  final _mapa = MapController();
  late LatLng _centro;
  late double _radioKm;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    final zona = widget.dispositivo.zona;
    final posicion = widget.dispositivo.ultimaPosicion;
    _centro = zona != null
        ? LatLng(zona.latitud, zona.longitud)
        : posicion != null
            ? LatLng(posicion.latitud, posicion.longitud)
            : _centroInicial;
    _radioKm = zona != null
        ? (zona.radioM / 1000).clamp(_radioMinimoKm, _radioMaximoKm).toDouble()
        : 15.0;
  }

  @override
  void dispose() {
    _mapa.dispose();
    super.dispose();
  }

  CameraFit get _encuadre => CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(puntosCirculo(_centro, _radioKm * 1000, lados: 16)),
        padding: const EdgeInsets.all(32),
      );

  void _encuadrar() => _mapa.fitCamera(_encuadre);

  Future<void> _guardar(Zona? zona) async {
    setState(() => _guardando = true);
    try {
      await cambiarZona(widget.dispositivo.id, zona);
      if (!mounted) return;
      avisar(context, zona == null
          ? 'Zona quitada'
          : 'Zona guardada; el vehículo la aplicará en unos segundos');
      Navigator.of(context).pop(widget.dispositivo.conZona(zona));
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        avisar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final tieneZona = widget.dispositivo.zona != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Zona permitida')),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: _mapa,
              options: MapOptions(
                initialCameraFit: _encuadre,
                onTap: (_, punto) => setState(() => _centro = punto),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.dashguard',
                  maxZoom: 19,
                ),
                capaZona(_centro, _radioKm * 1000, esquema.primary),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _centro,
                      width: 40,
                      height: 40,
                      alignment: Alignment.topCenter,
                      child: Icon(Icons.place, size: 36, color: esquema.primary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Toca el mapa para mover el centro. Si el vehículo sale del círculo, '
                    'recibirás una alerta.',
                    style: TextStyle(color: textoSecundario),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Radio'),
                      Expanded(
                        child: Slider(
                          value: _radioKm,
                          min: _radioMinimoKm,
                          max: _radioMaximoKm,
                          divisions: 199,
                          onChanged: (v) => setState(() => _radioKm = v),
                          onChangeEnd: (_) => _encuadrar(),
                        ),
                      ),
                      SizedBox(
                        width: 72,
                        child: Text(distancia(_radioKm * 1000), textAlign: TextAlign.end),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (tieneZona)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _guardando ? null : () => _guardar(null),
                            child: const Text('Quitar zona'),
                          ),
                        ),
                      if (tieneZona) const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _guardando
                              ? null
                              : () => _guardar(Zona(
                                    latitud: _centro.latitude,
                                    longitud: _centro.longitude,
                                    radioM: (_radioKm * 1000).round(),
                                  )),
                          child: const Text('Guardar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
