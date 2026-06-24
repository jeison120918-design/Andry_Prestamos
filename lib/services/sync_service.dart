import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart' show supabaseListo;
import 'auth_service.dart';

/// Tipos de operacion pendiente
enum OpTipo { insertar, actualizar, eliminar }

/// Una operacion pendiente de sincronizar
class OpPendiente {
  final String tabla;
  final OpTipo tipo;
  final Map<String, dynamic> datos;
  final String? localId; // id local (SQLite)
  final DateTime timestamp;

  OpPendiente({
    required this.tabla,
    required this.tipo,
    required this.datos,
    this.localId,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'tabla': tabla,
        'tipo': tipo.name,
        'datos': datos,
        'localId': localId,
        'timestamp': timestamp.toIso8601String(),
      };

  factory OpPendiente.fromJson(Map<String, dynamic> j) => OpPendiente(
        tabla: j['tabla'],
        tipo: OpTipo.values.firstWhere((e) => e.name == j['tipo']),
        datos: Map<String, dynamic>.from(j['datos']),
        localId: j['localId'],
        timestamp: DateTime.parse(j['timestamp']),
      );
}

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  static const String _pendingKey = 'sync_pending_ops';
  static const String _lastSyncKey = 'last_sync_ts';

  /// Acceso seguro: si Supabase no fue inicializado, devolvemos null y
  /// las operaciones de red se omiten silenciosamente (modo offline).
  SupabaseClient? get _sb {
    if (!supabaseListo) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  String? get _userId => AuthService().currentUserId;

  // ─────────────────────────────────────────────
  // COLA OFFLINE
  // ─────────────────────────────────────────────

  Future<List<OpPendiente>> _cargarCola() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list.map((e) => OpPendiente.fromJson(e)).toList();
  }

  Future<void> _guardarCola(List<OpPendiente> ops) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingKey, jsonEncode(ops.map((e) => e.toJson()).toList()));
  }

  /// Encola una operacion para cuando haya internet
  Future<void> encolar(OpPendiente op) async {
    final cola = await _cargarCola();
    cola.add(op);
    await _guardarCola(cola);
    // Intentar sincronizar inmediatamente si hay red
    final results = await Connectivity().checkConnectivity();
    if (_hayConexion(results) && _userId != null) {
      await sincronizar();
    }
  }

  // ─────────────────────────────────────────────
  // SINCRONIZACION PRINCIPAL
  // ─────────────────────────────────────────────

  /// Sincroniza: sube pendientes locales + baja cambios remotos
  Future<SyncResult> sincronizar() async {
    if (_sb == null) {
      return SyncResult(ok: false, msg: 'Nube no configurada');
    }
    if (_userId == null) return SyncResult(ok: false, msg: 'No autenticado');

    try {
      final results = await Connectivity()
          .checkConnectivity()
          .timeout(const Duration(seconds: 5),
              onTimeout: () => [ConnectivityResult.none]);
      if (!_hayConexion(results)) {
        return SyncResult(ok: false, msg: 'Sin conexión');
      }

      // 1. Subir operaciones pendientes locales
      final cola = await _cargarCola();
      final fallos = <OpPendiente>[];

      for (final op in cola) {
        final exito = await _ejecutarOp(op);
        if (!exito) fallos.add(op);
      }
      await _guardarCola(fallos);

      // 2. Bajar datos remotos (full pull por usuario)
      await _bajarDatosRemotos();

      // 3. Guardar timestamp de ultima sincronizacion
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastSyncKey, DateTime.now().toIso8601String());

      final pendientes = fallos.length;
      return SyncResult(
        ok: pendientes == 0,
        msg: pendientes == 0
            ? 'Sincronizado correctamente'
            : '$pendientes operaciones pendientes',
      );
    } catch (e) {
      return SyncResult(ok: false, msg: 'Error de sync: $e');
    }
  }

  Future<bool> _ejecutarOp(OpPendiente op) async {
    final sb = _sb;
    if (sb == null) return false;
    try {
      final datos = Map<String, dynamic>.from(op.datos);
      datos['user_id'] = _userId;

      switch (op.tipo) {
        case OpTipo.insertar:
          await sb
              .from(op.tabla)
              .upsert(datos, onConflict: 'id,user_id')
              .timeout(const Duration(seconds: 15));
          break;
        case OpTipo.actualizar:
          await sb
              .from(op.tabla)
              .upsert(datos, onConflict: 'id,user_id')
              .timeout(const Duration(seconds: 15));
          break;
        case OpTipo.eliminar:
          final id = datos['id'];
          if (id != null) {
            await sb
                .from(op.tabla)
                .delete()
                .eq('user_id', _userId!)
                .eq('id', id)
                .timeout(const Duration(seconds: 15));
          }
          break;
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  // ─────────────────────────────────────────────
  // BAJAR DATOS REMOTOS (con fusión de montos)
  // ─────────────────────────────────────────────

  Future<void> _bajarDatosRemotos() async {
    // Esta función devuelve los datos de Supabase al DBHelper para sincronizar.
    // La lógica de fusión (merge) se delega a DBHelper.sincronizarDesdeNube
    // para evitar dependencia circular.
    // Se llama desde SyncService y se le pasa el callback.
    // (ver DBHelper.sincronizarDesdeNube)
  }

  /// Descarga datos del servidor para este usuario y retorna como Map
  Future<Map<String, List<Map<String, dynamic>>>> descargarDatosNube() async {
    final sb = _sb;
    if (sb == null || _userId == null) return {};
    final resultado = <String, List<Map<String, dynamic>>>{};

    final tablas = [
      'prestamistas',
      'clientes',
      'prestamos',
      'cuotas',
      'pagos',
      'movimientos_capital',
    ];

    for (final tabla in tablas) {
      try {
        final rows = await sb
            .from(tabla)
            .select()
            .eq('user_id', _userId!)
            .timeout(const Duration(seconds: 20));
        resultado[tabla] = List<Map<String, dynamic>>.from(rows);
      } catch (_) {
        resultado[tabla] = [];
      }
    }
    return resultado;
  }

  // ─────────────────────────────────────────────
  // HELPERS PÚBLICOS
  // ─────────────────────────────────────────────

  Future<DateTime?> ultimaSincronizacion() async {
    final prefs = await SharedPreferences.getInstance();
    final ts = prefs.getString(_lastSyncKey);
    if (ts == null) return null;
    return DateTime.tryParse(ts);
  }

  Future<int> cantidadPendientes() async {
    final cola = await _cargarCola();
    return cola.length;
  }

  StreamSubscription<List<ConnectivityResult>>? _connSub;

  /// Escucha cambios de conectividad y sincroniza automáticamente
  void iniciarEscuchaConectividad(Function() onSync) {
    // Evitar múltiples suscripciones al volver a llamar.
    _connSub?.cancel();
    try {
      _connSub = Connectivity().onConnectivityChanged.listen(
          (List<ConnectivityResult> results) async {
        try {
          if (_hayConexion(results) && _userId != null && _sb != null) {
            await sincronizar();
            onSync();
          }
        } catch (_) {}
      }, onError: (_) {});
    } catch (_) {}
  }

  /// Devuelve true si hay al menos una conexión activa (no solo 'none')
  bool _hayConexion(List<ConnectivityResult> results) {
    return results.isNotEmpty &&
        results.any((r) => r != ConnectivityResult.none);
  }
}

class SyncResult {
  final bool ok;
  final String msg;
  SyncResult({required this.ok, required this.msg});
}
