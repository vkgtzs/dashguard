import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../datos.dart';
import '../formato.dart';
import '../modelos.dart';
import '../sesion.dart';
import 'comunes.dart';

class PantallaEvidencias extends StatefulWidget {
  const PantallaEvidencias({super.key, this.dispositivo});

  final Dispositivo? dispositivo;

  @override
  State<PantallaEvidencias> createState() => _PantallaEvidenciasState();
}

class _PantallaEvidenciasState extends State<PantallaEvidencias> {
  Map<String, String> _nombres = {};

  Future<Pagina<Evidencia>> _cargar(DateTime? antes) async {
    final d = widget.dispositivo;
    if (antes == null) _nombres = d != null ? {d.id: d.nombre} : await nombresVehiculos();
    return obtenerEvidencias(dispositivoId: d?.id, antes: antes);
  }

  @override
  Widget build(BuildContext context) {
    final general = widget.dispositivo == null;
    return ListaPaginada<Evidencia>(
      cargar: _cargar,
      fecha: (e) => e.fecha,
      vacio: 'Todavía no hay fotos ni videos',
      espacioFinal: 88,
      elemento: (context, e) {
        final vehiculo = _nombres[e.dispositivoId] ?? e.dispositivoId;
        return Card(
          child: ListTile(
            leading: Icon(iconoEvidencia(e.tipo)),
            title: Text('${textoEvidencia(e.tipo)} · ${fechaHora(e.fecha)}'),
            subtitle: Text([if (general) vehiculo, tamano(e.bytes)]
                .whereType<String>()
                .where((t) => t.isNotEmpty)
                .join(' · ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PantallaEvidencia(evidencia: e, nombreVehiculo: vehiculo),
              ),
            ),
          ),
        );
      },
    );
  }
}

class PantallaEvidencia extends StatefulWidget {
  const PantallaEvidencia({super.key, required this.evidencia, this.nombreVehiculo});

  final Evidencia evidencia;
  final String? nombreVehiculo;

  @override
  State<PantallaEvidencia> createState() => _PantallaEvidenciaState();
}

class _PantallaEvidenciaState extends State<PantallaEvidencia> {
  late Future<String> _url = urlEvidencia(widget.evidencia.id);

  Future<void> _abrir(Future<String> Function() enlace) async {
    try {
      final abierto =
          await launchUrl(Uri.parse(await enlace()), mode: LaunchMode.externalApplication);
      if (!abierto) throw Exception('No hay una aplicación para abrirlo');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.evidencia;
    final esFoto = e.tipo == 'foto';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.nombreVehiculo == null
            ? textoEvidencia(e.tipo)
            : '${textoEvidencia(e.tipo)} · ${widget.nombreVehiculo}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: esFoto
                ? FutureBuilder<String>(
                    future: _url,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return MensajeError(
                          error: snapshot.error,
                          alReintentar: () => setState(() => _url = urlEvidencia(e.id)),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return InteractiveViewer(
                        maxScale: 5,
                        child: Center(
                          child: Image.network(
                            snapshot.data!,
                            loadingBuilder: (context, imagen, progreso) => progreso == null
                                ? imagen
                                : const Center(child: CircularProgressIndicator()),
                            errorBuilder: (context, error, pila) =>
                                const Text('No se pudo cargar la foto'),
                          ),
                        ),
                      );
                    },
                  )
                : _ReproductorVideo(
                    evidenciaId: e.id,
                    alAbrirFuera: () => _abrir(() => urlEvidencia(e.id)),
                  ),
          ),
          SafeArea(
            top: false,
            child: ListTile(
              leading: const Icon(Icons.schedule),
              title: Text(fechaHora(e.fecha)),
              subtitle: Text(e.latitud == null || e.longitud == null
                  ? 'Ubicación no disponible'
                  : coordenadas(e.latitud!, e.longitud!)),
              trailing: e.latitud == null || e.longitud == null
                  ? null
                  : IconButton(
                      tooltip: 'Ver en el mapa',
                      icon: const Icon(Icons.map_outlined),
                      onPressed: () => _abrir(() async =>
                          'https://www.google.com/maps/search/?api=1&query=${e.latitud},${e.longitud}'),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reproduce el video dentro de la app con el enlace firmado del backend
class _ReproductorVideo extends StatefulWidget {
  const _ReproductorVideo({required this.evidenciaId, required this.alAbrirFuera});

  final String evidenciaId;

  /// Respaldo si el telefono no puede reproducirlo
  final VoidCallback alAbrirFuera;

  @override
  State<_ReproductorVideo> createState() => _ReproductorVideoState();
}

class _ReproductorVideoState extends State<_ReproductorVideo> {
  VideoPlayerController? _control;
  String? _error;

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  @override
  void dispose() {
    _control?.dispose();
    super.dispose();
  }

  Future<void> _preparar() async {
    VideoPlayerController? control;
    try {
      final url = await urlEvidencia(widget.evidenciaId);
      control = VideoPlayerController.networkUrl(Uri.parse(url));
      await control.initialize();
    } catch (e) {
      await control?.dispose();
      if (!mounted) return;
      setState(() => _error = e is ErrorApp ? e.mensaje : 'No se pudo cargar el video');
      return;
    }
    if (!mounted) {
      await control.dispose();
      return;
    }
    setState(() => _control = control);
    // En web el navegador puede bloquear la reproduccion automatica, no es un error
    control.play().catchError((_) {});
  }

  void _reintentar() {
    final anterior = _control;
    setState(() {
      _control = null;
      _error = null;
    });
    anterior?.dispose();
    _preparar();
  }

  void _alternar(VideoPlayerValue v) {
    final control = _control;
    if (control == null) return;
    if (v.isPlaying) {
      control.pause();
    } else if (v.position >= v.duration) {
      control.seekTo(Duration.zero).then((_) => control.play());
    } else {
      control.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    if (error != null) return _vistaError(context, error);
    final control = _control;
    if (control == null) return const Center(child: CircularProgressIndicator());

    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: control,
      builder: (context, v, _) {
        if (v.hasError) return _vistaError(context, 'No se pudo reproducir el video');
        final terminado = !v.isPlaying && v.position >= v.duration;
        return Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: v.aspectRatio,
                  child: GestureDetector(
                    onTap: () => _alternar(v),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        VideoPlayer(control),
                        if (!v.isPlaying)
                          Container(
                            decoration: const BoxDecoration(
                              color: Colors.black45,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Icon(
                              terminado ? Icons.replay : Icons.play_arrow,
                              size: 48,
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: VideoProgressIndicator(
                control,
                allowScrubbing: true,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
            Row(
              children: [
                const SizedBox(width: 4),
                IconButton(
                  tooltip: v.isPlaying ? 'Pausar' : 'Reproducir',
                  icon: Icon(v.isPlaying
                      ? Icons.pause
                      : terminado
                          ? Icons.replay
                          : Icons.play_arrow),
                  onPressed: () => _alternar(v),
                ),
                Text('${_tiempo(v.position)} / ${_tiempo(v.duration)}'),
                const Spacer(),
                IconButton(
                  tooltip: 'Abrir en otra aplicación',
                  icon: const Icon(Icons.open_in_new),
                  onPressed: widget.alAbrirFuera,
                ),
                const SizedBox(width: 4),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _vistaError(BuildContext context, String mensaje) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.videocam_off_outlined,
                size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(mensaje, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _reintentar,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: widget.alAbrirFuera,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Abrir en otra aplicación'),
            ),
          ],
        ),
      ),
    );
  }
}

String _tiempo(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
