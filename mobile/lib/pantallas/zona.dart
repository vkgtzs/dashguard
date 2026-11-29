import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';

import '../datos.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import 'comunes.dart';

/// Centro de Tijuana, si el vehiculo no tiene zona ni ubicacion
const _centroInicial = LatLng(32.5149, -117.0382);
const _radioMinimoKm = 0.5;
const _radioMaximoKm = 100.0;

/// Elige en el mapa la zona permitida del vehiculo. Devuelve el vehiculo actualizado al guardar.
class PantallaZona extends StatefulWidget {
  const PantallaZona({super.key, required this.dispositivo});

  final Dispositivo dispositivo;

  @override
  State<PantallaZona> createState() => _PantallaZonaState();
}

class _PantallaZonaState extends State<PantallaZona> {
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

  /// Zoom para que el circulo quepa en pantalla
  double get _zoom => (14 - math.log(_radioKm) / math.ln2).clamp(5, 15).toDouble();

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
              key: ValueKey(_zoom.round()),
              options: MapOptions(
                initialCenter: _centro,
                initialZoom: _zoom,
                onTap: (_, punto) => setState(() => _centro = punto),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.dashguard',
                  maxZoom: 19,
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: _centro,
                      radius: _radioKm * 1000,
                      useRadiusInMeter: true,
                      color: esquema.primary.withValues(alpha: 0.12),
                      borderColor: esquema.primary,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _centro,
                      width: 40,
                      height: 40,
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
                        ),
                      ),
                      SizedBox(
                        width: 64,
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
