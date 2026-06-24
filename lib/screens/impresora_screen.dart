import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import '../utils/bluetooth_printer_service.dart';
import '../main.dart';

/// Pantalla para escanear, vincular y conectar una impresora termica Bluetooth.
class ImpresoraScreen extends StatefulWidget {
  const ImpresoraScreen({super.key});

  @override
  State<ImpresoraScreen> createState() => _ImpresoraScreenState();
}

class _ImpresoraScreenState extends State<ImpresoraScreen> {
  final _svc = BluetoothPrinterService();
  List<BluetoothInfo> dispositivos = [];
  bool cargando = false;
  bool btOn = false;
  bool conectado = false;
  String? mensaje;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      cargando = true;
      mensaje = null;
    });
    final ok = await _svc.requestPermissions();
    if (!ok) {
      setState(() {
        cargando = false;
        mensaje = 'Permisos de Bluetooth no concedidos';
      });
      return;
    }
    btOn = await _svc.bluetoothEncendido();
    if (!btOn) {
      setState(() {
        cargando = false;
        mensaje =
            'El Bluetooth esta apagado. Enciendelo desde los ajustes del telefono.';
      });
      return;
    }
    dispositivos = await _svc.dispositivosVinculados();
    conectado = await _svc.estaConectado();
    setState(() {
      cargando = false;
    });
  }

  Future<void> _conectar(BluetoothInfo d) async {
    setState(() {
      cargando = true;
      mensaje = null;
    });
    final ok = await _svc.conectar(d);
    conectado = ok;
    setState(() {
      cargando = false;
      mensaje = ok
          ? 'Conectado a ${d.name}'
          : 'No se pudo conectar a ${d.name}';
    });
  }

  Future<void> _desconectar() async {
    await _svc.desconectar();
    conectado = false;
    setState(() {
      mensaje = 'Desconectado';
    });
  }

  Future<void> _imprimirPrueba() async {
    setState(() => mensaje = 'Imprimiendo prueba...');
    final ok = await _svc.imprimirTicket((g) {
      final bytes = <int>[];
      bytes.addAll(g.text('PRUEBA DE IMPRESION',
          styles: const PosStyles(
              align: PosAlign.center,
              bold: true,
              height: PosTextSize.size2,
              width: PosTextSize.size2)));
      bytes.addAll(g.text(AndryPrestamosApp.nombreNegocio,
          styles: const PosStyles(align: PosAlign.center)));
      bytes.addAll(g.hr());
      bytes.addAll(g.text('Sistema desarrollado por',
          styles: const PosStyles(align: PosAlign.center)));
      bytes.addAll(g.text(AndryPrestamosApp.creadorSistema,
          styles: const PosStyles(align: PosAlign.center, bold: true)));
      bytes.addAll(g.text('Tel: ${AndryPrestamosApp.creadorTelefono}',
          styles: const PosStyles(align: PosAlign.center)));
      bytes.addAll(g.feed(2));
      bytes.addAll(g.cut());
      return bytes;
    });
    setState(() {
      mensaje = ok
          ? 'Prueba enviada correctamente'
          : 'No se pudo imprimir. Verifica la conexion.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Impresora Bluetooth'),
        actions: [
          IconButton(
            onPressed: cargando ? null : _cargar,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refrescar',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: btOn ? const Color(0xFF1B3A22) : const Color(0xFF3A2A0D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: btOn
                      ? const Color(0xFF2E6B3A)
                      : const Color(0xFFAA6600)),
            ),
            child: Row(
              children: [
                Icon(
                  btOn ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                  color: btOn ? Colors.green : Colors.orange,
                  size: 32,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        btOn ? 'Bluetooth encendido' : 'Bluetooth apagado',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        conectado
                            ? 'Conectado a ${_svc.dispositivoActual?.name ?? "impresora"}'
                            : 'Sin conexion activa',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (mensaje != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0D2035),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF1A5276)),
              ),
              child: Text(mensaje!,
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: conectado ? _imprimirPrueba : null,
                  icon: const Icon(Icons.print),
                  label: const Text('Imprimir prueba'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: conectado ? _desconectar : null,
                  icon: const Icon(Icons.link_off),
                  label: const Text('Desconectar'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('DISPOSITIVOS VINCULADOS',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                  fontSize: 12,
                )),
          ),
          const SizedBox(height: 6),
          if (cargando)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (dispositivos.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              alignment: Alignment.center,
              child: const Text(
                'No hay impresoras vinculadas.\n\n'
                'Primero empareja tu impresora desde los ajustes Bluetooth '
                'del telefono y vuelve aqui.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
            )
          else
            ...dispositivos.map((d) {
              final esEsta = _svc.dispositivoActual?.macAdress == d.macAdress &&
                  conectado;
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: Icon(
                    esEsta ? Icons.print : Icons.print_outlined,
                    color: esEsta
                        ? AndryPrestamosApp.verdePrincipal
                        : Colors.grey,
                  ),
                  title: Text(d.name),
                  subtitle: Text(d.macAdress,
                      style: const TextStyle(fontSize: 11)),
                  trailing: esEsta
                      ? const Chip(
                          label: Text('CONECTADO',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                          backgroundColor:
                              AndryPrestamosApp.verdePrincipal,
                        )
                      : TextButton(
                          onPressed: () => _conectar(d),
                          child: const Text('Conectar'),
                        ),
                ),
              );
            }),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E3526),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Recomendado: impresoras termicas Bluetooth tipo POS de 58 mm '
              '(MTP-58, GOOJPRT, Xprinter, etc.). Asegurate de que la '
              'impresora este encendida, vinculada en los ajustes del '
              'telefono y a menos de 5 metros del dispositivo.',
              style: TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              AndryPrestamosApp.creadorFirma,
              style: const TextStyle(
                color: Colors.white60,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
