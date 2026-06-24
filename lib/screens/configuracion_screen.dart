import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:path/path.dart' as p;
import '../database/db_helper.dart';
import '../models/prestamista.dart';
import '../models/cliente.dart';
import '../main.dart';
import '../utils/cliente_export_service.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../widgets/sync_status_widget.dart';
import 'mi_perfil_screen.dart';
import 'impresora_screen.dart';
import 'login_screen.dart';

class ConfiguracionScreen extends StatefulWidget {
  const ConfiguracionScreen({super.key});

  @override
  State<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

class _ConfiguracionScreenState extends State<ConfiguracionScreen> {
  Prestamista? prestamista;
  bool _loadingExport = false;
  bool _loadingImport = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    prestamista = await DBHelper().getPrestamistaUnico();
    if (mounted) setState(() {});
  }

  // ── Backup completo de la BD ──────────────────────────────────────────────
  Future<void> _exportarBackupCompleto() async {
    try {
      final origen = await DBHelper().getDbPath();
      final tmp = await getTemporaryDirectory();
      final destino = p.join(tmp.path,
          'backup_andry_${DateTime.now().millisecondsSinceEpoch}.db');
      await File(origen).copy(destino);
      await Share.shareXFiles([XFile(destino)],
          text: 'Backup completo Andry Prestamos');
    } catch (e) {
      if (!mounted) return;
      _mostrarError('Error al exportar backup: $e');
    }
  }

  // ── Exportar clientes específicos ─────────────────────────────────────────
  Future<void> _exportarClientesEspecificos() async {
    final clientes = await DBHelper()
        .getClientes(prestamistaId: prestamista?.id);

    if (clientes.isEmpty) {
      if (!mounted) return;
      _mostrarError('No hay clientes registrados.');
      return;
    }

    // Mostrar selector de clientes
    if (!mounted) return;
    final seleccionados = await showDialog<List<int>>(
      context: context,
      builder: (_) => _SelectorClientesDialog(clientes: clientes),
    );

    if (seleccionados == null || seleccionados.isEmpty) return;

    setState(() => _loadingExport = true);
    await ClienteExportService.exportarClientes(
      seleccionados,
      onError: (msg) {
        if (mounted) _mostrarError(msg);
      },
      onSuccess: (msg) {
        if (mounted) _mostrarExito(msg);
      },
    );
    if (mounted) setState(() => _loadingExport = false);
  }

  // ── Importar clientes desde archivo JSON ──────────────────────────────────
  Future<void> _importarClientes() async {
    // Preguntar modo (merge o reemplazar)
    if (!mounted) return;
    final modo = await showDialog<String>(
      context: context,
      builder: (_) => const _ModoImportDialog(),
    );
    if (modo == null) return;

    setState(() => _loadingImport = true);
    final result = await ClienteExportService.importarDesdeArchivo(modo: modo);
    if (!mounted) {
      setState(() => _loadingImport = false);
      return;
    }
    setState(() => _loadingImport = false);

    if (result.esCancelado) return;

    if (result.esError) {
      _mostrarError(result.mensajeError ?? 'Error desconocido');
      return;
    }

    // Éxito
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF152A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF43A047)),
            const SizedBox(width: 8),
            const Text('Importación exitosa',
                style: TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _infoRow('Clientes importados', '${result.importados}'),
            if (result.omitidos > 0)
              _infoRow('Omitidos (ya existían)', '${result.omitidos}'),
            if (result.nombres.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Clientes importados:',
                  style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
              const SizedBox(height: 6),
              ...result.nombres.map((n) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.person,
                            color: Color(0xFF43A047), size: 16),
                        const SizedBox(width: 6),
                        Flexible(
                            child: Text(n,
                                style: const TextStyle(color: Colors.white))),
                      ],
                    ),
                  )),
            ]
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Aceptar',
                style: TextStyle(color: Color(0xFFFFC107))),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String val) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.white70)),
            Text(val,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
      );

  void _mostrarError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(color: Colors.white)),
      backgroundColor: const Color(0xFFD32F2F),
    ));
  }

  Future<void> _cerrarSesion() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF152A1A),
        title: const Text('Cerrar sesión',
            style: TextStyle(color: Colors.white)),
        content: const Text(
            'Tus datos locales se conservan. Podrás iniciar sesión nuevamente para sincronizar.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AndryPrestamosApp.rojoMora),
              child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (confirm != true) return;
    await AuthService().cerrarSesion();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _sincronizarAhora() async {
    if (!AuthService().isLoggedIn) {
      _mostrarError('Debes iniciar sesión para sincronizar');
      return;
    }
    _mostrarExito('Sincronizando...');
    final result = await SyncService().sincronizar();
    await DBHelper().sincronizarDesdeNube();
    if (!mounted) return;
    if (result.ok) {
      _mostrarExito('✓ ${result.msg}');
    } else {
      _mostrarError(result.msg);
    }
  }

  void _mostrarExito(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(color: Colors.white)),
      backgroundColor: const Color(0xFF1A6B2A),
    ));
  }

  // ── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListView(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AndryPrestamosApp.verdeOscuro,
                  AndryPrestamosApp.verdePrincipal,
                ],
              ),
            ),
            child: Column(
              children: [
                const Icon(Icons.account_balance_wallet,
                    color: AndryPrestamosApp.dorado, size: 50),
                const SizedBox(height: 8),
                const Text('ANDRY PRESTAMOS',
                    style: TextStyle(
                      color: AndryPrestamosApp.dorado,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                      letterSpacing: 2,
                    )),
                const SizedBox(height: 4),
                const Text('Sistema de Control de Préstamos',
                    style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 8),
                Text('Versión 2.1.0',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // ─── SECCIÓN SINCRONIZACIÓN EN LA NUBE ───────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text('SINCRONIZACIÓN EN LA NUBE',
                style: TextStyle(
                    color: AndryPrestamosApp.dorado,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(child: AuthService().isLoggedIn
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.check_circle,
                                color: Color(0xFF43A047), size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Conectado como ${AuthService().currentUser?.email ?? ''}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.white54),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ]),
                          const SizedBox(height: 4),
                          const SyncStatusWidget(),
                        ],
                      )
                    : const Text('No has iniciado sesión',
                        style: TextStyle(color: Colors.white54, fontSize: 13)),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.sync, color: Color(0xFF43A047)),
            title: const Text('Sincronizar ahora'),
            subtitle: const Text('Subir y bajar datos desde la nube',
                style: TextStyle(color: Colors.white60)),
            onTap: _sincronizarAhora,
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: AndryPrestamosApp.rojoMora),
            title: const Text('Cerrar sesión',
                style: TextStyle(color: AndryPrestamosApp.rojoMora)),
            subtitle: const Text('Los datos locales se conservan',
                style: TextStyle(color: Colors.white60)),
            onTap: _cerrarSesion,
          ),
          const Divider(),

          // Perfil
          ListTile(
            leading: const Icon(Icons.person_pin,
                color: AndryPrestamosApp.verdePrincipal),
            title: const Text('Mi Perfil'),
            subtitle: Text(prestamista?.nombre ?? 'No configurado',
                style: const TextStyle(color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MiPerfilScreen()));
              _cargar();
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.phone, color: Colors.blue),
            title: const Text('Teléfono del prestamista'),
            subtitle: Text(
                prestamista?.telefono ?? AndryPrestamosApp.telefonoDueno,
                style: const TextStyle(color: Colors.white60)),
          ),
          const ListTile(
            leading: Icon(Icons.attach_money, color: Colors.teal),
            title: Text('Moneda'),
            subtitle: Text('Peso Dominicano (RD\$)',
                style: TextStyle(color: Colors.white60)),
          ),
          const Divider(),

          // Impresora
          ListTile(
            leading: const Icon(Icons.print, color: Colors.indigo),
            title: const Text('Impresora Bluetooth'),
            subtitle: const Text('Configurar impresora térmica POS',
                style: TextStyle(color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ImpresoraScreen())),
          ),
          const Divider(),

          // ─── SECCIÓN BACKUP / EXPORTACIÓN ────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text('RESPALDO Y TRANSFERENCIA',
                style: TextStyle(
                    color: AndryPrestamosApp.dorado,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2)),
          ),

          // Backup completo
          ListTile(
            leading: const Icon(Icons.backup, color: Colors.blue),
            title: const Text('Exportar backup completo'),
            subtitle: const Text('Toda la información (.db)',
                style: TextStyle(color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right),
            onTap: _exportarBackupCompleto,
          ),
          const Divider(indent: 16, endIndent: 16),

          // Exportar clientes específicos
          ListTile(
            leading: _loadingExport
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AndryPrestamosApp.verdePrincipal))
                : const Icon(Icons.person_add_alt_1,
                    color: AndryPrestamosApp.verdePrincipal),
            title: const Text('Exportar clientes específicos'),
            subtitle: const Text(
                'Selecciona clientes con sus préstamos y pagos para enviar a otro dispositivo',
                style: TextStyle(color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right),
            onTap: _loadingExport ? null : _exportarClientesEspecificos,
          ),
          const Divider(indent: 16, endIndent: 16),

          // Importar clientes
          ListTile(
            leading: _loadingImport
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AndryPrestamosApp.dorado))
                : const Icon(Icons.file_upload_outlined,
                    color: AndryPrestamosApp.dorado),
            title: const Text('Importar clientes'),
            subtitle: const Text(
                'Carga un archivo .json de clientes exportado desde otro dispositivo',
                style: TextStyle(color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right),
            onTap: _loadingImport ? null : _importarClientes,
          ),
          const Divider(),

          // ─── INFO ─────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3526),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AndryPrestamosApp.verdePrincipal.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.info_outline,
                          color: AndryPrestamosApp.dorado),
                      const SizedBox(width: 8),
                      const Text('Acerca de la app',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              fontSize: 15)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Andry Préstamos es un sistema OFFLINE para un solo prestamista por teléfono. '
                    'Toda la información se guarda en este dispositivo.\n\n'
                    'Modalidades soportadas: Diaria, Semanal y Mensual.\n\n'
                    'La penalidad se aplica como RÉDITO DIARIO PRORRATEADO. '
                    'Si un cliente paga antes de completar la semana o el mes, '
                    'solo se cobra la fracción de días transcurridos desde el vencimiento.\n\n'
                    '✅ Exporta clientes específicos para enviarlos a otro dispositivo con el mismo sistema.\n'
                    '✅ Recuerda exportar backup periódicamente.',
                    style: TextStyle(
                        color: Colors.white,
                        height: 1.6,
                        fontSize: 13),
                  ),
                ],
              ),
            ),
          ),

          // Soporte
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3526),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.headset_mic,
                      color: AndryPrestamosApp.verdePrincipal, size: 20),
                  const SizedBox(width: 10),
                  const Text('Soporte: ',
                      style: TextStyle(
                          color: Colors.white70, fontSize: 13)),
                  const Text('829-796-4283',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Marca del creador
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AndryPrestamosApp.verdeOscuro.withValues(alpha: 0.9),
                    AndryPrestamosApp.verdePrincipal.withValues(alpha: 0.9),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const Icon(Icons.code,
                      color: AndryPrestamosApp.dorado, size: 22),
                  const SizedBox(height: 6),
                  const Text('Sistema desarrollado por',
                      style: TextStyle(color: Colors.white70, fontSize: 11)),
                  const SizedBox(height: 4),
                  Text(AndryPrestamosApp.creadorSistema,
                      style: const TextStyle(
                        color: AndryPrestamosApp.dorado,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        letterSpacing: 1.5,
                      )),
                  Text('Tel: ${AndryPrestamosApp.creadorTelefono}',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 12)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Diálogo selector de clientes ─────────────────────────────────────────
class _SelectorClientesDialog extends StatefulWidget {
  final List<Cliente> clientes;
  const _SelectorClientesDialog({required this.clientes});

  @override
  State<_SelectorClientesDialog> createState() =>
      _SelectorClientesDialogState();
}

class _SelectorClientesDialogState extends State<_SelectorClientesDialog> {
  final Set<int> _seleccionados = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF152A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Seleccionar clientes',
          style: TextStyle(color: Colors.white, fontSize: 17)),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Botones de todos/ninguno
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() =>
                      _seleccionados.addAll(widget.clientes.map((c) => c.id!))),
                  child: const Text('Todos',
                      style: TextStyle(color: AndryPrestamosApp.dorado)),
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => _seleccionados.clear()),
                  child: const Text('Ninguno',
                      style: TextStyle(color: Colors.white54)),
                ),
                const Spacer(),
                Text('${_seleccionados.length} sel.',
                    style: const TextStyle(color: Colors.white60)),
              ],
            ),
            const Divider(color: Colors.white12),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.clientes.length,
                itemBuilder: (_, i) {
                  final c = widget.clientes[i];
                  final sel = _seleccionados.contains(c.id);
                  return CheckboxListTile(
                    value: sel,
                    activeColor: AndryPrestamosApp.verdePrincipal,
                    checkColor: Colors.white,
                    onChanged: (v) => setState(() => v == true
                        ? _seleccionados.add(c.id!)
                        : _seleccionados.remove(c.id)),
                    title: Text(c.nombre,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 14)),
                    subtitle: c.cedula.isNotEmpty
                        ? Text(c.cedula,
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 12))
                        : null,
                    dense: true,
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar',
              style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton.icon(
          onPressed: _seleccionados.isEmpty
              ? null
              : () => Navigator.pop(context, _seleccionados.toList()),
          icon: const Icon(Icons.share, size: 18),
          label: Text('Exportar (${_seleccionados.length})'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AndryPrestamosApp.verdePrincipal,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

// ─── Diálogo modo de importación ──────────────────────────────────────────
class _ModoImportDialog extends StatelessWidget {
  const _ModoImportDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF152A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.file_upload_outlined,
              color: AndryPrestamosApp.dorado),
          SizedBox(width: 8),
          Text('Importar clientes',
              style: TextStyle(color: Colors.white, fontSize: 17)),
        ],
      ),
      content: const Text(
        '¿Cómo deseas manejar clientes que ya existen en este dispositivo?',
        style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar',
              style: TextStyle(color: Colors.white38)),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context, 'merge'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white70,
            side: const BorderSide(color: Colors.white30),
          ),
          child: const Text('Omitir duplicados'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, 'reemplazar'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AndryPrestamosApp.verdePrincipal,
            foregroundColor: Colors.white,
          ),
          child: const Text('Importar todo'),
        ),
      ],
    );
  }
}
