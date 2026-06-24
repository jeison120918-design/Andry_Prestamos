import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import '../models/prestamo.dart';
import '../models/cliente.dart';
import '../models/cuota.dart';
import '../models/pago.dart';
import '../models/prestamista.dart';
import '../utils/formato.dart';
import '../utils/calculadora_penalidad.dart';
import '../main.dart';

/// Construye los bytes ESC/POS para imprimir el RECIBO DE PAGO de una cuota.
///
/// Estructura del ticket (papel 58mm):
///   - Encabezado con nombre/telefono del prestamista (negocio)
///   - Numero de recibo y fecha
///   - Datos del cliente
///   - Datos del prestamo / cuota
///   - Desglose del pago (capital + penalidad)
///   - Saldo restante del prestamo
///   - Firma de J.F.B SYSTEM (creador) al pie
List<int> construirReciboPago({
  required Generator g,
  required Prestamista? prestamista,
  required Cliente cliente,
  required Prestamo prestamo,
  required Cuota cuota,
  required Pago pago,
  required double saldoPendiente,
}) {
  final List<int> bytes = [];

  final nombreNegocio =
      (prestamista?.nombre.trim().isNotEmpty == true)
          ? prestamista!.nombre
          : AndryPrestamosApp.nombreNegocio;
  final telNegocio = (prestamista?.telefono.trim().isNotEmpty == true)
      ? prestamista!.telefono
      : AndryPrestamosApp.telefonoDueno;

  // ===== ENCABEZADO =====
  bytes.addAll(g.text(
    nombreNegocio.toUpperCase(),
    styles: const PosStyles(
      align: PosAlign.center,
      bold: true,
      height: PosTextSize.size2,
      width: PosTextSize.size2,
    ),
  ));
  bytes.addAll(g.text('Tel: $telNegocio',
      styles: const PosStyles(align: PosAlign.center)));
  if (prestamista?.direccion.trim().isNotEmpty == true) {
    bytes.addAll(g.text(prestamista!.direccion,
        styles: const PosStyles(align: PosAlign.center)));
  }
  bytes.addAll(g.hr());
  bytes.addAll(g.text('RECIBO DE PAGO',
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
      )));
  bytes.addAll(g.hr());

  // ===== DATOS DEL RECIBO =====
  bytes.addAll(g.row([
    PosColumn(text: 'Recibo:', width: 5),
    PosColumn(
        text: '#${pago.id ?? '-'}',
        width: 7,
        styles: const PosStyles(align: PosAlign.right, bold: true)),
  ]));
  bytes.addAll(g.row([
    PosColumn(text: 'Fecha:', width: 5),
    PosColumn(
        text: formatoFechaStr(pago.fecha),
        width: 7,
        styles: const PosStyles(align: PosAlign.right)),
  ]));

  bytes.addAll(g.hr(ch: '.'));

  // ===== CLIENTE =====
  bytes.addAll(g.text('CLIENTE',
      styles: const PosStyles(bold: true, align: PosAlign.left)));
  bytes.addAll(g.text(cliente.nombre));
  if (cliente.cedula.trim().isNotEmpty) {
    bytes.addAll(g.text('Ced: ${cliente.cedula}'));
  }
  if (cliente.telefono.trim().isNotEmpty) {
    bytes.addAll(g.text('Tel: ${cliente.telefono}'));
  }

  bytes.addAll(g.hr(ch: '.'));

  // ===== PRESTAMO / CUOTA =====
  bytes.addAll(g.row([
    PosColumn(text: 'Prestamo:', width: 6),
    PosColumn(
        text: '#${prestamo.id}',
        width: 6,
        styles: const PosStyles(align: PosAlign.right)),
  ]));
  bytes.addAll(g.row([
    PosColumn(text: 'Cuota:', width: 6),
    PosColumn(
        text: '#${cuota.numero} / ${prestamo.numCuotas}',
        width: 6,
        styles: const PosStyles(align: PosAlign.right)),
  ]));
  bytes.addAll(g.row([
    PosColumn(text: 'Modalidad:', width: 6),
    PosColumn(
        text: modalidadLabel(prestamo.modalidad),
        width: 6,
        styles: const PosStyles(align: PosAlign.right)),
  ]));
  bytes.addAll(g.row([
    PosColumn(text: 'Vence:', width: 6),
    PosColumn(
        text: formatoFechaStr(cuota.fechaVencimiento),
        width: 6,
        styles: const PosStyles(align: PosAlign.right)),
  ]));

  bytes.addAll(g.hr(ch: '.'));

  // ===== DESGLOSE DEL PAGO =====
  bytes.addAll(g.text('DETALLE DEL PAGO',
      styles: const PosStyles(bold: true)));
  bytes.addAll(g.row([
    PosColumn(text: 'Capital cuota', width: 7),
    PosColumn(
        text: formatoMoneda(pago.monto),
        width: 5,
        styles: const PosStyles(align: PosAlign.right)),
  ]));
  if (pago.penalidad > 0) {
    bytes.addAll(g.row([
      PosColumn(text: 'Mora/Penalidad', width: 7),
      PosColumn(
          text: formatoMoneda(pago.penalidad),
          width: 5,
          styles: const PosStyles(align: PosAlign.right)),
    ]));
  }
  bytes.addAll(g.hr());
  bytes.addAll(g.row([
    PosColumn(
        text: 'TOTAL PAGADO',
        width: 6,
        styles: const PosStyles(bold: true)),
    PosColumn(
        text: formatoMoneda(pago.monto + pago.penalidad),
        width: 6,
        styles: const PosStyles(
            align: PosAlign.right,
            bold: true,
            height: PosTextSize.size2,
            width: PosTextSize.size2)),
  ]));
  bytes.addAll(g.hr());

  // Estado de la cuota
  final estadoCuota = cuota.estaPagada ? 'PAGADA' : 'PARCIAL';
  bytes.addAll(g.row([
    PosColumn(text: 'Estado cuota:', width: 6),
    PosColumn(
        text: estadoCuota,
        width: 6,
        styles: const PosStyles(align: PosAlign.right, bold: true)),
  ]));

  bytes.addAll(g.row([
    PosColumn(text: 'Saldo prestamo:', width: 6),
    PosColumn(
        text: formatoMoneda(saldoPendiente),
        width: 6,
        styles: const PosStyles(align: PosAlign.right, bold: true)),
  ]));

  if (pago.observaciones.trim().isNotEmpty) {
    bytes.addAll(g.hr(ch: '.'));
    bytes.addAll(g.text('Obs: ${pago.observaciones}'));
  }

  bytes.addAll(g.hr());
  bytes.addAll(g.text('Gracias por su pago',
      styles: const PosStyles(align: PosAlign.center, bold: true)));
  bytes.addAll(g.feed(1));

  // ===== FIRMA DEL CREADOR =====
  bytes.addAll(g.text('--------------------------------',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.text('Sistema desarrollado por',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.text(AndryPrestamosApp.creadorSistema,
      styles: const PosStyles(align: PosAlign.center, bold: true)));
  bytes.addAll(g.text('Tel: ${AndryPrestamosApp.creadorTelefono}',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.feed(2));
  bytes.addAll(g.cut());

  return bytes;
}

/// Construye los bytes ESC/POS para imprimir el DETALLE COMPLETO de un
/// prestamo: datos del cliente, datos del prestamo y cronograma de cuotas.
List<int> construirDetallePrestamo({
  required Generator g,
  required Prestamista? prestamista,
  required Cliente cliente,
  required Prestamo prestamo,
  required List<Cuota> cuotas,
  required double totalCobrado,
  required double saldoPendiente,
  required double moraVigente,
}) {
  final List<int> bytes = [];

  final nombreNegocio =
      (prestamista?.nombre.trim().isNotEmpty == true)
          ? prestamista!.nombre
          : AndryPrestamosApp.nombreNegocio;
  final telNegocio = (prestamista?.telefono.trim().isNotEmpty == true)
      ? prestamista!.telefono
      : AndryPrestamosApp.telefonoDueno;

  // ===== ENCABEZADO =====
  bytes.addAll(g.text(
    nombreNegocio.toUpperCase(),
    styles: const PosStyles(
      align: PosAlign.center,
      bold: true,
      height: PosTextSize.size2,
      width: PosTextSize.size2,
    ),
  ));
  bytes.addAll(g.text('Tel: $telNegocio',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.hr());
  bytes.addAll(g.text('DETALLE DE PRESTAMO',
      styles: const PosStyles(align: PosAlign.center, bold: true)));
  bytes.addAll(g.text('#${prestamo.id}',
      styles: const PosStyles(align: PosAlign.center, bold: true)));
  bytes.addAll(g.hr());

  // ===== CLIENTE =====
  bytes.addAll(g.text('CLIENTE', styles: const PosStyles(bold: true)));
  bytes.addAll(g.text(cliente.nombre));
  if (cliente.cedula.trim().isNotEmpty) {
    bytes.addAll(g.text('Ced: ${cliente.cedula}'));
  }
  if (cliente.telefono.trim().isNotEmpty) {
    bytes.addAll(g.text('Tel: ${cliente.telefono}'));
  }
  if (cliente.direccion.trim().isNotEmpty) {
    bytes.addAll(g.text('Dir: ${cliente.direccion}'));
  }

  bytes.addAll(g.hr(ch: '.'));

  // ===== DATOS DEL PRESTAMO =====
  bytes.addAll(g.text('DATOS DEL PRESTAMO',
      styles: const PosStyles(bold: true)));
  bytes.addAll(_kv(g, 'Capital', formatoMoneda(prestamo.capital)));
  bytes.addAll(
      _kv(g, 'Interes', '${prestamo.tasaInteres.toStringAsFixed(2)}%'));
  bytes.addAll(_kv(g, 'Monto total', formatoMoneda(prestamo.montoTotal)));
  bytes.addAll(_kv(g, 'Modalidad', modalidadLabel(prestamo.modalidad)));
  bytes.addAll(_kv(g, 'No. cuotas', '${prestamo.numCuotas}'));
  bytes.addAll(_kv(g, 'Inicio', formatoFechaStr(prestamo.fechaInicio)));
  bytes.addAll(_kv(
      g,
      'Penal./dia',
      formatoMoneda(
          penalidadPorDia(prestamo.modalidad, prestamo.montoPenalidad))));

  bytes.addAll(g.hr(ch: '.'));

  // ===== CRONOGRAMA =====
  bytes.addAll(g.text('CRONOGRAMA',
      styles: const PosStyles(bold: true)));
  // Cabecera: # / Fecha / Monto / Estado
  bytes.addAll(g.row([
    PosColumn(text: '#', width: 1, styles: const PosStyles(bold: true)),
    PosColumn(text: 'Vence', width: 4, styles: const PosStyles(bold: true)),
    PosColumn(
        text: 'Monto',
        width: 4,
        styles: const PosStyles(bold: true, align: PosAlign.right)),
    PosColumn(
        text: 'Est.',
        width: 3,
        styles: const PosStyles(bold: true, align: PosAlign.right)),
  ]));

  for (final c in cuotas) {
    String estado;
    if (c.estaPagada) {
      estado = 'PAG';
    } else if (estaEnMora(c)) {
      estado = 'MOR';
    } else {
      estado = 'PEN';
    }
    bytes.addAll(g.row([
      PosColumn(text: '${c.numero}', width: 1),
      PosColumn(text: _fechaCorta(c.fechaVencimiento), width: 4),
      PosColumn(
          text: formatoMoneda(c.monto).replaceAll('RD\$ ', ''),
          width: 4,
          styles: const PosStyles(align: PosAlign.right)),
      PosColumn(
          text: estado,
          width: 3,
          styles: const PosStyles(align: PosAlign.right)),
    ]));
  }

  bytes.addAll(g.hr());

  // ===== RESUMEN FINANCIERO =====
  bytes.addAll(_kv(g, 'Total cobrado', formatoMoneda(totalCobrado),
      bold: true));
  bytes.addAll(_kv(g, 'Saldo', formatoMoneda(saldoPendiente), bold: true));
  bytes.addAll(_kv(g, 'Mora vigente', formatoMoneda(moraVigente),
      bold: true));

  bytes.addAll(g.hr());
  bytes.addAll(g.feed(1));

  // ===== FIRMAS =====
  bytes.addAll(g.text('_______________________',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.text('Firma del cliente',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.feed(2));
  bytes.addAll(g.text('_______________________',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.text('Prestamista',
      styles: const PosStyles(align: PosAlign.center)));

  bytes.addAll(g.feed(1));

  // ===== FIRMA DEL CREADOR =====
  bytes.addAll(g.text('--------------------------------',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.text('Sistema desarrollado por',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.text(AndryPrestamosApp.creadorSistema,
      styles: const PosStyles(align: PosAlign.center, bold: true)));
  bytes.addAll(g.text('Tel: ${AndryPrestamosApp.creadorTelefono}',
      styles: const PosStyles(align: PosAlign.center)));
  bytes.addAll(g.feed(2));
  bytes.addAll(g.cut());

  return bytes;
}

List<int> _kv(Generator g, String k, String v, {bool bold = false}) {
  return g.row([
    PosColumn(text: k, width: 6, styles: PosStyles(bold: bold)),
    PosColumn(
        text: v,
        width: 6,
        styles: PosStyles(align: PosAlign.right, bold: bold)),
  ]);
}

/// Convierte yyyy-MM-dd en dd/MM (corto para ahorrar columnas en el ticket).
String _fechaCorta(String iso) {
  if (iso.length < 10) return iso;
  try {
    final d = DateTime.parse(iso);
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  } catch (_) {
    return iso;
  }
}
