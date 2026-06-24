import 'package:flutter/material.dart';
import '../services/sync_service.dart';
import '../services/auth_service.dart';
import '../main.dart';

class SyncStatusWidget extends StatefulWidget {
  const SyncStatusWidget({super.key});
  @override
  State<SyncStatusWidget> createState() => _SyncStatusWidgetState();
}

class _SyncStatusWidgetState extends State<SyncStatusWidget> {
  bool _sincronizando = false;
  String _estado = '';
  DateTime? _ultimaSync;
  int _pendientes = 0;

  @override
  void initState() {
    super.initState();
    _cargarEstado();
  }

  Future<void> _cargarEstado() async {
    final ultima = await SyncService().ultimaSincronizacion();
    final pendientes = await SyncService().cantidadPendientes();
    if (mounted) {
      setState(() {
        _ultimaSync = ultima;
        _pendientes = pendientes;
      });
    }
  }

  Future<void> _sincronizarAhora() async {
    if (!AuthService().isLoggedIn) return;
    setState(() { _sincronizando = true; _estado = 'Sincronizando...'; });
    final result = await SyncService().sincronizar();
    if (!mounted) return;
    setState(() {
      _sincronizando = false;
      _estado = result.msg;
      _ultimaSync = DateTime.now();
      _pendientes = 0;
    });
    await _cargarEstado();
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService().isLoggedIn) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF152A1A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _pendientes > 0
              ? AndryPrestamosApp.naranjaAlerta.withValues(alpha: 0.4)
              : AndryPrestamosApp.verdePrincipal.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_sincronizando)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(AndryPrestamosApp.verdeClaro),
              ),
            )
          else
            Icon(
              _pendientes > 0 ? Icons.cloud_upload : Icons.cloud_done,
              size: 16,
              color: _pendientes > 0
                  ? AndryPrestamosApp.naranjaAlerta
                  : AndryPrestamosApp.verdeClaro,
            ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              _sincronizando
                  ? 'Sincronizando...'
                  : _pendientes > 0
                      ? '$_pendientes cambios pendientes'
                      : _estado.isNotEmpty
                          ? _estado
                          : _ultimaSync != null
                              ? 'Sincronizado'
                              : 'Sin sincronizar',
              style: TextStyle(
                fontSize: 11,
                color: _pendientes > 0
                    ? AndryPrestamosApp.naranjaAlerta
                    : Colors.white54,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: _sincronizando ? null : _sincronizarAhora,
            child: const Icon(Icons.refresh, size: 16, color: Colors.white38),
          ),
        ],
      ),
    );
  }
}
