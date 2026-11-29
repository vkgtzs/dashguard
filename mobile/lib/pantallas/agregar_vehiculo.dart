import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../datos.dart';
import '../tema.dart';
import 'comunes.dart';

/// Formulario para dar de alta un vehiculo; al guardar muestra su configuracion
class PantallaAgregarVehiculo extends StatefulWidget {
  const PantallaAgregarVehiculo({super.key});

  @override
  State<PantallaAgregarVehiculo> createState() => _PantallaAgregarVehiculoState();
}

class _PantallaAgregarVehiculoState extends State<PantallaAgregarVehiculo> {
  final _formulario = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _id = TextEditingController();
  bool _guardando = false;

  static final _formatoId = RegExp(r'^[a-z0-9-]{1,80}$');

  @override
  void dispose() {
    _nombre.dispose();
    _id.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() => _guardando = true);
    try {
      final (dispositivo, configuracion) =
          await crearDispositivo(_id.text.trim().toLowerCase(), _nombre.text.trim());
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => PantallaConfiguracionVehiculo(
          nombre: dispositivo.nombre,
          configuracion: configuracion,
        ),
      ));
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        avisar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Agregar vehículo')),
      body: Form(
        key: _formulario,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nombre del vehículo',
                hintText: 'Ej. Camioneta de reparto',
                prefixIcon: Icon(Icons.directions_car),
              ),
              validator: (v) {
                final n = v?.trim() ?? '';
                return n.isEmpty || n.length > 80 ? 'Escribe un nombre de 1 a 80 caracteres' : null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _id,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'ID del dispositivo',
                hintText: 'Ej. dashguard-pi-002',
                helperText: 'Minúsculas, números y guiones. No se puede cambiar después.',
                prefixIcon: Icon(Icons.memory),
              ),
              validator: (v) => _formatoId.hasMatch(v?.trim().toLowerCase() ?? '')
                  ? null
                  : 'Usa solo minúsculas, números y guiones',
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _guardando ? null : _guardar,
              icon: _guardando
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add),
              label: const Text('Agregar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Muestra el dispositivo.json que se copia a la Raspberry. La clave no se vuelve a mostrar.
class PantallaConfiguracionVehiculo extends StatelessWidget {
  const PantallaConfiguracionVehiculo({super.key, required this.nombre, required this.configuracion});

  final String nombre;
  final String configuracion;

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Configurar el dispositivo')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, color: verdeDashGuard, size: 32),
              const SizedBox(width: 12),
              Expanded(child: Text('"$nombre" se agregó a tu cuenta', style: texto.titleMedium)),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            color: verdeClaro,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, color: textoPrincipal),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Copia esta configuración ahora: la clave no se vuelve a mostrar. '
                      'No la compartas, da acceso al vehículo.',
                      style: texto.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('dispositivo.json', style: texto.titleSmall),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: bordeSuave),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              configuracion,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: textoPrincipal),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: configuracion));
              if (context.mounted) avisar(context, 'Configuración copiada');
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copiar'),
          ),
          const SizedBox(height: 24),
          Text('En la Raspberry del vehículo', style: texto.titleSmall),
          const SizedBox(height: 8),
          Text(
            '1. Guarda el texto en ~/dashguard/config/dispositivo.json\n'
            '2. Ejecuta: chmod 600 ~/dashguard/config/dispositivo.json\n'
            '3. Reinicia: systemctl --user restart dashguard\n'
            '4. En menos de un minuto el vehículo aparecerá "En línea".',
            style: texto.bodyMedium,
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }
}
