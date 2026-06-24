import 'dart:async';
import 'package:flutter/services.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// Servicio centralizado para manejar la conexion e impresion
/// con impresoras termicas Bluetooth (POS) tipo 58mm o 80mm.
///
/// Uso tipico:
///   final svc = BluetoothPrinterService();
///   await svc.requestPermissions();
///   final dispositivos = await svc.dispositivosVinculados();
///   await svc.conectar(dispositivos.first);
///   await svc.imprimirTicket(builder);
class BluetoothPrinterService {
  static final BluetoothPrinterService _instance =
      BluetoothPrinterService._internal();
  factory BluetoothPrinterService() => _instance;
  BluetoothPrinterService._internal();

  /// Ultimo dispositivo conectado (se recuerda durante la sesion).
  BluetoothInfo? dispositivoActual;

  /// Ancho de papel preferido. 58 mm = 32 columnas, 80 mm = 48 columnas.
  /// La mayoria de impresoras portatiles que se usan en Republica Dominicana
  /// son de 58 mm.
  PaperSize anchoPapel = PaperSize.mm58;

  /// Solicita permisos de Bluetooth y ubicacion necesarios en Android 12+.
  Future<bool> requestPermissions() async {
    try {
      final estados = await [
        Permission.bluetooth,
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
        Permission.location,
      ].request();
      // Si al menos los permisos de conexion estan otorgados, podemos seguir.
      final connectOk = estados[Permission.bluetoothConnect]?.isGranted ?? true;
      final scanOk = estados[Permission.bluetoothScan]?.isGranted ?? true;
      return connectOk && scanOk;
    } catch (_) {
      // En versiones viejas de Android los permisos no aplican, asumimos ok.
      return true;
    }
  }

  /// Indica si el bluetooth esta encendido.
  Future<bool> bluetoothEncendido() async {
    try {
      return await PrintBluetoothThermal.bluetoothEnabled;
    } catch (_) {
      return false;
    }
  }

  /// Lista los dispositivos Bluetooth ya emparejados/vinculados al telefono.
  Future<List<BluetoothInfo>> dispositivosVinculados() async {
    try {
      return await PrintBluetoothThermal.pairedBluetooths;
    } on PlatformException {
      return [];
    }
  }

  /// Indica si actualmente hay una conexion activa con la impresora.
  Future<bool> estaConectado() async {
    try {
      return await PrintBluetoothThermal.connectionStatus;
    } catch (_) {
      return false;
    }
  }

  /// Intenta conectar a una impresora. Si ya estaba conectado a otra,
  /// se desconecta primero.
  Future<bool> conectar(BluetoothInfo dispositivo) async {
    try {
      if (await estaConectado()) {
        await PrintBluetoothThermal.disconnect;
      }
      final ok = await PrintBluetoothThermal.connect(
          macPrinterAddress: dispositivo.macAdress);
      if (ok) dispositivoActual = dispositivo;
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<void> desconectar() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}
    dispositivoActual = null;
  }

  /// Imprime un ticket usando un builder ESC/POS.
  ///
  /// El [builder] recibe un [Generator] ya configurado con el ancho de papel
  /// y debe retornar la lista de bytes a enviar a la impresora.
  Future<bool> imprimirTicket(
      List<int> Function(Generator) builder) async {
    try {
      if (!await estaConectado()) return false;
      final profile = await CapabilityProfile.load();
      final generator = Generator(anchoPapel, profile);
      final bytes = builder(generator);
      return await PrintBluetoothThermal.writeBytes(bytes);
    } catch (_) {
      return false;
    }
  }
}
