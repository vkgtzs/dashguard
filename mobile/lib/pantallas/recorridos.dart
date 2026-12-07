import 'package:material_ui/material_ui.dart';

import '../datos.dart';
import '../formato.dart';
import '../modelos.dart';
import 'comunes.dart';
import 'mapa_recorrido.dart';

class PantallaRecorridos extends StatefulWidget {
  const PantallaRecorridos({super.key, required this.dispositivo});

  final Dispositivo dispositivo;

  @override
  State<PantallaRecorridos> createState() => _PantallaRecorridosState();
}

class _PantallaRecorridosState extends State<PantallaRecorridos> {
  bool _incluirNoValidos = false;
  DateTime? _dia;

  Future<void> _elegirDia() async {
    final hoy = DateTime.now();
    final elegido = await showDatePicker(
      context: context,
      initialDate: _dia ?? hoy,
      firstDate: DateTime(2026),
      lastDate: hoy,
    );
    if (elegido != null) setState(() => _dia = DateTime(elegido.year, elegido.month, elegido.day));
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dispositivo;
    return Column(
      children: [
        SwitchListTile(
          title: const Text('Mostrar recorridos sin desplazamiento'),
          subtitle: const Text('Cuando el dispositivo se movió sin hacer un viaje'),
          value: _incluirNoValidos,
          onChanged: (valor) => setState(() => _incluirNoValidos = valor),
        ),
        ListTile(
          leading: const Icon(Icons.calendar_today),
          title: Text(_dia == null ? 'Todas las fechas' : 'Recorridos del ${soloFecha(_dia!)}'),
          trailing: _dia == null
              ? null
              : IconButton(
                  tooltip: 'Quitar filtro',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _dia = null),
                ),
          onTap: _elegirDia,
        ),
        const Divider(height: 1),
        Expanded(
          child: ListaPaginada<Sesion>(
            key: ValueKey((_incluirNoValidos, _dia)),
            cargar: (antes) => obtenerSesiones(d.id,
                antes: antes, incluirNoValidos: _incluirNoValidos, dia: _dia),
            fecha: (s) => s.inicio,
            vacio: 'Este vehículo todavía no tiene recorridos',
            espacioFinal: 88,
            elemento: (context, s) {
              final sinViaje = s.valido == false;
              return Card(
                child: ListTile(
                  leading: Icon(
                    sinViaje ? Icons.do_not_disturb_on_outlined : iconoVerificacion(s.verificacion),
                    color: sinViaje
                        ? Theme.of(context).colorScheme.outline
                        : colorVerificacion(s.verificacion),
                  ),
                  title: Text(fechaHora(s.inicio)),
                  subtitle: Text(
                    '${s.conductor ?? textoVerificacion(s.verificacion)}\n'
                    '${sinViaje ? 'Sin desplazamiento' : distancia(s.distanciaM)}'
                    '${!sinViaje && s.parcial == true ? ' (parcial, con tramos sin señal)' : ''}'
                    '${s.fin == null ? ' · en curso' : ''}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PantallaMapaRecorrido(
                        sesion: s,
                        nombreVehiculo: d.nombre,
                        limiteKmh: d.limiteVelocidadKmh,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
