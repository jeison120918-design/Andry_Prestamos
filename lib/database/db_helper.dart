import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

import '../models/prestamista.dart';
import '../models/cliente.dart';
import '../models/prestamo.dart';
import '../models/cuota.dart';
import '../models/pago.dart';
import '../models/movimiento_capital.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';

class DBHelper {
  static final DBHelper _instance = DBHelper._internal();
  factory DBHelper() => _instance;
  DBHelper._internal();

  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB();
    return _db!;
  }

  Future<Database> _initDB() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = join(dir.path, 'andry_prestamos.db');
    return await openDatabase(
      path,
      version: 4,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE prestamistas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        cedula TEXT,
        telefono TEXT,
        direccion TEXT,
        capital_inicial REAL DEFAULT 0,
        fecha_registro TEXT,
        user_id TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE clientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        prestamista_id INTEGER NOT NULL,
        nombre TEXT NOT NULL,
        cedula TEXT,
        telefono TEXT,
        direccion TEXT,
        referencia TEXT,
        fecha_registro TEXT,
        user_id TEXT,
        FOREIGN KEY(prestamista_id) REFERENCES prestamistas(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE prestamos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        cliente_id INTEGER NOT NULL,
        capital REAL NOT NULL,
        tasa_interes REAL NOT NULL,
        monto_total REAL NOT NULL,
        modalidad TEXT NOT NULL,
        num_cuotas INTEGER NOT NULL,
        fecha_inicio TEXT NOT NULL,
        monto_penalidad REAL DEFAULT 0,
        estado TEXT DEFAULT 'activo',
        user_id TEXT,
        FOREIGN KEY(cliente_id) REFERENCES clientes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE cuotas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        prestamo_id INTEGER NOT NULL,
        numero INTEGER NOT NULL,
        monto REAL NOT NULL,
        fecha_vencimiento TEXT NOT NULL,
        pagada INTEGER DEFAULT 0,
        monto_pagado REAL DEFAULT 0,
        fecha_pago TEXT,
        penalidad_aplicada REAL DEFAULT 0,
        user_id TEXT,
        FOREIGN KEY(prestamo_id) REFERENCES prestamos(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE pagos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        cuota_id INTEGER NOT NULL,
        monto REAL NOT NULL,
        penalidad REAL DEFAULT 0,
        fecha TEXT NOT NULL,
        observaciones TEXT,
        user_id TEXT,
        FOREIGN KEY(cuota_id) REFERENCES cuotas(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE movimientos_capital (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tipo TEXT NOT NULL,
        monto REAL NOT NULL,
        descripcion TEXT,
        fecha TEXT NOT NULL,
        referencia_id INTEGER,
        user_id TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS movimientos_capital (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          tipo TEXT NOT NULL,
          monto REAL NOT NULL,
          descripcion TEXT,
          fecha TEXT NOT NULL,
          referencia_id INTEGER
        )
      ''');
    }
    if (oldVersion < 4) {
      // Agregar columna user_id a todas las tablas
      final tablas = ['prestamistas', 'clientes', 'prestamos', 'cuotas', 'pagos', 'movimientos_capital'];
      for (final t in tablas) {
        try {
          await db.execute('ALTER TABLE $t ADD COLUMN user_id TEXT');
        } catch (_) {} // Ya existe => ignorar
      }
    }
  }

  String? get _userId => AuthService().currentUserId;

  // ─────────────────────────────────────────────
  // Helper: encolar sync
  // ─────────────────────────────────────────────
  Future<void> _encolarSync(String tabla, OpTipo tipo, Map<String, dynamic> datos) async {
    final uid = _userId;
    if (uid == null) return;
    await SyncService().encolar(OpPendiente(
      tabla: tabla,
      tipo: tipo,
      datos: {...datos, 'user_id': uid},
      timestamp: DateTime.now(),
    ));
  }

  // ─────────────────────────────────────────────
  // PRESTAMISTA ÚNICO
  // ─────────────────────────────────────────────
  Future<Prestamista?> getPrestamistaUnico() async {
    final db = await database;
    final res = await db.query('prestamistas', orderBy: 'id ASC', limit: 1);
    if (res.isEmpty) return null;
    return Prestamista.fromMap(res.first);
  }

  Future<bool> hayPrestamistaConfigurado() async {
    final p = await getPrestamistaUnico();
    return p != null;
  }

  Future<int> insertPrestamista(Prestamista p) async {
    final db = await database;
    final uid = _userId;
    final map = p.toMap();
    if (uid != null) map['user_id'] = uid;
    final id = await db.insert('prestamistas', map);
    if (p.capitalInicial > 0) {
      await insertMovimientoCapital(MovimientoCapital(
        tipo: 'inyeccion',
        monto: p.capitalInicial,
        descripcion: 'Capital inicial de apertura',
        fecha: p.fechaRegistro,
      ));
    }
    await _encolarSync('prestamistas', OpTipo.insertar, {...map, 'id': id});
    return id;
  }

  Future<int> updatePrestamista(Prestamista p) async {
    final db = await database;
    final uid = _userId;
    final map = p.toMap();
    if (uid != null) map['user_id'] = uid;
    final r = await db.update('prestamistas', map, where: 'id = ?', whereArgs: [p.id]);
    await _encolarSync('prestamistas', OpTipo.actualizar, map);
    return r;
  }

  // ─────────────────────────────────────────────
  // MOVIMIENTOS DE CAPITAL
  // ─────────────────────────────────────────────
  Future<int> insertMovimientoCapital(MovimientoCapital m) async {
    final db = await database;
    final uid = _userId;
    final map = m.toMap();
    if (uid != null) map['user_id'] = uid;
    final id = await db.insert('movimientos_capital', map);
    await _encolarSync('movimientos_capital', OpTipo.insertar, {...map, 'id': id});
    return id;
  }

  Future<List<MovimientoCapital>> getMovimientosCapital() async {
    final db = await database;
    final res = await db.query('movimientos_capital', orderBy: 'id DESC');
    return res.map((m) => MovimientoCapital.fromMap(m)).toList();
  }

  Future<double> getCapitalActual() async {
    final db = await database;
    final r2 = await db.rawQuery('''
      SELECT
        IFNULL((SELECT SUM(CASE WHEN tipo='inyeccion' OR tipo='pago_recibido' THEN monto ELSE -monto END)
                FROM movimientos_capital), 0)
        AS capital_actual
    ''');
    final val = r2.first['capital_actual'];
    return val != null ? (val as num).toDouble() : 0.0;
  }

  Future<double> getCapitalEnPrestamos() async {
    final db = await database;
    final r = await db.rawQuery(
        "SELECT IFNULL(SUM(capital),0) AS total FROM prestamos WHERE estado != 'pagado'");
    return (r.first['total'] as num).toDouble();
  }

  // ─────────────────────────────────────────────
  // CLIENTES
  // ─────────────────────────────────────────────
  Future<int> insertCliente(Cliente c) async {
    final db = await database;
    final uid = _userId;
    final map = c.toMap();
    if (uid != null) map['user_id'] = uid;
    final id = await db.insert('clientes', map);
    await _encolarSync('clientes', OpTipo.insertar, {...map, 'id': id});
    return id;
  }

  Future<List<Cliente>> getClientes({int? prestamistaId}) async {
    final db = await database;
    final res = prestamistaId == null
        ? await db.query('clientes', orderBy: 'nombre')
        : await db.query('clientes',
            where: 'prestamista_id = ?',
            whereArgs: [prestamistaId],
            orderBy: 'nombre');
    return res.map((m) => Cliente.fromMap(m)).toList();
  }

  Future<Cliente?> getCliente(int id) async {
    final db = await database;
    final res = await db.query('clientes', where: 'id = ?', whereArgs: [id]);
    if (res.isEmpty) return null;
    return Cliente.fromMap(res.first);
  }

  Future<int> updateCliente(Cliente c) async {
    final db = await database;
    final uid = _userId;
    final map = c.toMap();
    if (uid != null) map['user_id'] = uid;
    final r = await db.update('clientes', map, where: 'id = ?', whereArgs: [c.id]);
    await _encolarSync('clientes', OpTipo.actualizar, map);
    return r;
  }

  Future<int> deleteCliente(int id) async {
    final db = await database;
    final r = await db.delete('clientes', where: 'id = ?', whereArgs: [id]);
    await _encolarSync('clientes', OpTipo.eliminar, {'id': id});
    return r;
  }

  // ─────────────────────────────────────────────
  // PRESTAMOS
  // ─────────────────────────────────────────────
  Future<int> insertPrestamo(Prestamo p) async {
    final db = await database;
    final uid = _userId;
    final map = p.toMap();
    if (uid != null) map['user_id'] = uid;
    final id = await db.insert('prestamos', map);
    await insertMovimientoCapital(MovimientoCapital(
      tipo: 'prestamo_otorgado',
      monto: p.capital,
      descripcion: 'Préstamo otorgado #$id',
      fecha: p.fechaInicio,
      referenciaId: id,
    ));
    await _encolarSync('prestamos', OpTipo.insertar, {...map, 'id': id});
    return id;
  }

  Future<List<Prestamo>> getPrestamos({int? clienteId}) async {
    final db = await database;
    final res = clienteId == null
        ? await db.query('prestamos', orderBy: 'id DESC')
        : await db.query('prestamos',
            where: 'cliente_id = ?',
            whereArgs: [clienteId],
            orderBy: 'id DESC');
    return res.map((m) => Prestamo.fromMap(m)).toList();
  }

  Future<Prestamo?> getPrestamo(int id) async {
    final db = await database;
    final res = await db.query('prestamos', where: 'id = ?', whereArgs: [id]);
    if (res.isEmpty) return null;
    return Prestamo.fromMap(res.first);
  }

  Future<int> updatePrestamo(Prestamo p) async {
    final db = await database;
    final uid = _userId;
    final map = p.toMap();
    if (uid != null) map['user_id'] = uid;
    final r = await db.update('prestamos', map, where: 'id = ?', whereArgs: [p.id]);
    await _encolarSync('prestamos', OpTipo.actualizar, map);
    return r;
  }

  Future<int> deletePrestamo(int id) async {
    final db = await database;
    final r = await db.delete('prestamos', where: 'id = ?', whereArgs: [id]);
    await _encolarSync('prestamos', OpTipo.eliminar, {'id': id});
    return r;
  }

  // ─────────────────────────────────────────────
  // CUOTAS
  // ─────────────────────────────────────────────
  Future<int> insertCuota(Cuota c) async {
    final db = await database;
    final uid = _userId;
    final map = c.toMap();
    if (uid != null) map['user_id'] = uid;
    final id = await db.insert('cuotas', map);
    await _encolarSync('cuotas', OpTipo.insertar, {...map, 'id': id});
    return id;
  }

  Future<void> insertCuotasBatch(List<Cuota> cuotas) async {
    final db = await database;
    final uid = _userId;
    final batch = db.batch();
    for (final c in cuotas) {
      final map = c.toMap();
      if (uid != null) map['user_id'] = uid;
      batch.insert('cuotas', map);
    }
    final ids = await batch.commit();
    // Encolar todas
    for (int i = 0; i < cuotas.length; i++) {
      final map = cuotas[i].toMap();
      if (uid != null) map['user_id'] = uid;
      if (ids[i] != null) map['id'] = ids[i];
      await _encolarSync('cuotas', OpTipo.insertar, map);
    }
  }

  Future<List<Cuota>> getCuotas(int prestamoId) async {
    final db = await database;
    final res = await db.query('cuotas',
        where: 'prestamo_id = ?',
        whereArgs: [prestamoId],
        orderBy: 'numero ASC');
    return res.map((m) => Cuota.fromMap(m)).toList();
  }

  Future<Cuota?> getCuota(int id) async {
    final db = await database;
    final res = await db.query('cuotas', where: 'id = ?', whereArgs: [id]);
    if (res.isEmpty) return null;
    return Cuota.fromMap(res.first);
  }

  Future<int> updateCuota(Cuota c) async {
    final db = await database;
    final uid = _userId;
    final map = c.toMap();
    if (uid != null) map['user_id'] = uid;
    final r = await db.update('cuotas', map, where: 'id = ?', whereArgs: [c.id]);
    await _encolarSync('cuotas', OpTipo.actualizar, map);
    return r;
  }

  Future<List<Cuota>> getTodasLasCuotas() async {
    final db = await database;
    final res = await db.query('cuotas', orderBy: 'fecha_vencimiento ASC');
    return res.map((m) => Cuota.fromMap(m)).toList();
  }

  // ─────────────────────────────────────────────
  // PAGOS
  // ─────────────────────────────────────────────
  Future<int> insertPago(Pago p) async {
    final db = await database;
    final uid = _userId;
    final map = p.toMap();
    if (uid != null) map['user_id'] = uid;
    final id = await db.insert('pagos', map);
    await insertMovimientoCapital(MovimientoCapital(
      tipo: 'pago_recibido',
      monto: p.monto + p.penalidad,
      descripcion: 'Pago recibido cuota #${p.cuotaId}',
      fecha: p.fecha,
      referenciaId: p.cuotaId,
    ));
    await _encolarSync('pagos', OpTipo.insertar, {...map, 'id': id});
    return id;
  }

  Future<List<Pago>> getPagosPorCuota(int cuotaId) async {
    final db = await database;
    final res = await db.query('pagos',
        where: 'cuota_id = ?', whereArgs: [cuotaId], orderBy: 'id DESC');
    return res.map((m) => Pago.fromMap(m)).toList();
  }

  Future<List<Pago>> getTodosLosPagos() async {
    final db = await database;
    final res = await db.query('pagos', orderBy: 'fecha DESC');
    return res.map((m) => Pago.fromMap(m)).toList();
  }

  // ─────────────────────────────────────────────
  // SINCRONIZAR DESDE NUBE (MERGE)
  // ─────────────────────────────────────────────
  /// Descarga datos de Supabase y los fusiona con la BD local.
  /// Estrategia de fusión para montos: se suman si hay conflicto.
  /// FIX: envuelta en try/catch — antes, un fallo de red dejaba la app
  /// colgada porque esta función se llamaba con `await` en el login.
  Future<void> sincronizarDesdeNube() async {
    try {
      await _sincronizarDesdeNubeInterno();
    } catch (e) {
      // Silencioso: nunca debe propagarse y congelar la UI.
      // ignore: avoid_print
      print('sincronizarDesdeNube falló: $e');
    }
  }

  Future<void> _sincronizarDesdeNubeInterno() async {
    final datos = await SyncService().descargarDatosNube();
    final db = await database;

    // ── Prestamista ──
    final remotoPrestamistas = datos['prestamistas'] ?? [];
    for (final rp in remotoPrestamistas) {
      final localRes = await db.query('prestamistas', where: 'id = ?', whereArgs: [rp['id']]);
      if (localRes.isEmpty) {
        // No existe local → insertar
        final m = _remotoALocal(rp);
        await db.insert('prestamistas', m);
      } else {
        // Existe → mantener local (el prestamista local es el dueño)
      }
    }

    // ── Clientes ──
    final remotosClientes = datos['clientes'] ?? [];
    for (final rc in remotosClientes) {
      final localRes = await db.query('clientes', where: 'id = ?', whereArgs: [rc['id']]);
      if (localRes.isEmpty) {
        await db.insert('clientes', _remotoALocal(rc));
      } else {
        // Actualizar datos básicos pero no sobrescribir
        await db.update('clientes', _remotoALocal(rc), where: 'id = ?', whereArgs: [rc['id']]);
      }
    }

    // ── Prestamos ──
    final remotasPrestamos = datos['prestamos'] ?? [];
    for (final rp in remotasPrestamos) {
      final localRes = await db.query('prestamos', where: 'id = ?', whereArgs: [rp['id']]);
      if (localRes.isEmpty) {
        await db.insert('prestamos', _remotoALocal(rp));
      } else {
        await db.update('prestamos', _remotoALocal(rp), where: 'id = ?', whereArgs: [rp['id']]);
      }
    }

    // ── Cuotas (merge: monto_pagado = max de ambos) ──
    final remotasCuotas = datos['cuotas'] ?? [];
    for (final rc in remotasCuotas) {
      final localRes = await db.query('cuotas', where: 'id = ?', whereArgs: [rc['id']]);
      if (localRes.isEmpty) {
        await db.insert('cuotas', _remotoALocal(rc));
      } else {
        final local = localRes.first;
        // MERGE: tomar el mayor monto_pagado (fusión de pagos)
        final localMontoPagado = (local['monto_pagado'] as num?)?.toDouble() ?? 0;
        final remotoMontoPagado = (rc['monto_pagado'] as num?)?.toDouble() ?? 0;
        final mergedMontoPagado = localMontoPagado >= remotoMontoPagado
            ? localMontoPagado
            : remotoMontoPagado;
        final merged = _remotoALocal(rc);
        merged['monto_pagado'] = mergedMontoPagado;
        // Si cualquiera dice pagada=1, marcar como pagada
        final localPagada = (local['pagada'] as int?) ?? 0;
        final remotaPagada = (rc['pagada'] as int?) ?? 0;
        merged['pagada'] = (localPagada == 1 || remotaPagada == 1) ? 1 : 0;
        await db.update('cuotas', merged, where: 'id = ?', whereArgs: [rc['id']]);
      }
    }

    // ── Pagos (insertar si no existe, sumar si hay conflicto de monto) ──
    final remotoPagos = datos['pagos'] ?? [];
    for (final rp in remotoPagos) {
      final localRes = await db.query('pagos', where: 'id = ?', whereArgs: [rp['id']]);
      if (localRes.isEmpty) {
        await db.insert('pagos', _remotoALocal(rp));
      } else {
        // Pago ya existe → actualizar con monto mayor (merge)
        final local = localRes.first;
        final localMonto = (local['monto'] as num?)?.toDouble() ?? 0;
        final remotoMonto = (rp['monto'] as num?)?.toDouble() ?? 0;
        final merged = _remotoALocal(rp);
        merged['monto'] = localMonto >= remotoMonto ? localMonto : remotoMonto;
        await db.update('pagos', merged, where: 'id = ?', whereArgs: [rp['id']]);
      }
    }

    // ── Movimientos Capital (insertar si no existe) ──
    final remotosMovs = datos['movimientos_capital'] ?? [];
    for (final rm in remotosMovs) {
      final localRes = await db.query('movimientos_capital', where: 'id = ?', whereArgs: [rm['id']]);
      if (localRes.isEmpty) {
        await db.insert('movimientos_capital', _remotoALocal(rm));
      }
      // Movimientos no se modifican (son inmutables)
    }
  }

  /// Quita user_id del mapa remoto para insertar en SQLite local
  Map<String, dynamic> _remotoALocal(Map<String, dynamic> remoto) {
    final m = Map<String, dynamic>.from(remoto);
    // user_id se puede guardar localmente si la columna existe (v4+)
    return m;
  }

  // ─────────────────────────────────────────────
  // DASHBOARD
  // ─────────────────────────────────────────────
  Future<double> sumarCapitalActivo() async => await getCapitalEnPrestamos();

  Future<double> sumarTotalCobrado() async {
    final db = await database;
    final r = await db.rawQuery(
        "SELECT IFNULL(SUM(monto + penalidad),0) AS total FROM pagos");
    return (r.first['total'] as num).toDouble();
  }

  Future<double> sumarPendiente() async {
    final db = await database;
    final r = await db.rawQuery(
        "SELECT IFNULL(SUM(monto - monto_pagado),0) AS total FROM cuotas WHERE pagada = 0");
    return (r.first['total'] as num).toDouble();
  }

  Future<int> contarCuotasVencidasHoy() async {
    final db = await database;
    final hoyStr = _ymd(DateTime.now());
    final r = await db.rawQuery(
        "SELECT COUNT(*) AS c FROM cuotas WHERE pagada = 0 AND fecha_vencimiento = ?",
        [hoyStr]);
    return (r.first['c'] as int);
  }

  Future<int> contarCuotasEnMora() async {
    final db = await database;
    final hoyStr = _ymd(DateTime.now());
    final r = await db.rawQuery(
        "SELECT COUNT(*) AS c FROM cuotas WHERE pagada = 0 AND fecha_vencimiento < ?",
        [hoyStr]);
    return (r.first['c'] as int);
  }

  String _ymd(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  Future<String> getDbPath() async {
    final dir = await getApplicationDocumentsDirectory();
    return join(dir.path, 'andry_prestamos.db');
  }

  Future<File> exportarDB(String destino) async {
    final origen = await getDbPath();
    return await File(origen).copy(destino);
  }
}
