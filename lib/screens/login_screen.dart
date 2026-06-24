import 'package:flutter/material.dart';
import '../main.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../database/db_helper.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';

/// Pantalla de Login + Registro unificada.
///
/// - Permite iniciar sesión en una cuenta ya creada.
/// - Permite registrarse desde la propia app (crear una cuenta nueva).
/// - Incluye opción "Mantener sesión iniciada" para no tener que
///   loguearse cada vez que se abre la aplicación.
///
/// El registro desde aquí crea la cuenta en Supabase Auth y luego
/// envía al usuario al Onboarding para que complete los datos del
/// prestamista (nombre, cédula, capital inicial, etc.).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _passConfirm = TextEditingController();

  bool _modoRegistro = false;
  bool _cargando = false;
  bool _verPass = false;
  bool _mantenerSesion = true;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    // Cargar la preferencia previa del usuario
    _cargarMantenerSesion();
  }

  Future<void> _cargarMantenerSesion() async {
    final valor = await AuthService().getMantenerSesion();
    if (!mounted) return;
    setState(() => _mantenerSesion = valor);
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _passConfirm.dispose();
    super.dispose();
  }

  void _cambiarModo() {
    setState(() {
      _modoRegistro = !_modoRegistro;
      _error = null;
      _info = null;
      _passConfirm.clear();
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _cargando = true;
      _error = null;
      _info = null;
    });

    if (_modoRegistro) {
      await _registrar();
    } else {
      await _iniciarSesion();
    }
  }

  Future<void> _iniciarSesion() async {
    final result = await AuthService().iniciarSesion(
      email: _email.text,
      password: _pass.text,
      mantenerSesion: _mantenerSesion,
    );

    if (!mounted) return;

    if (result.success) {
      // FIX: sincronización con timeout para que no congele la pantalla
      // si Supabase no responde. Si falla, igual se entra a la app.
      try {
        await SyncService()
            .sincronizar()
            .timeout(const Duration(seconds: 15));
        await DBHelper()
            .sincronizarDesdeNube()
            .timeout(const Duration(seconds: 15));
      } catch (_) {}

      // Iniciar escucha de conectividad
      try {
        SyncService().iniciarEscuchaConectividad(() {});
      } catch (_) {}

      if (!mounted) return;

      // Si ya tiene prestamista configurado → HomeScreen
      // Si no (cuenta recién creada que aún no completó datos) → Onboarding
      bool configurado = false;
      try {
        configurado = await DBHelper()
            .hayPrestamistaConfigurado()
            .timeout(const Duration(seconds: 8), onTimeout: () => false);
      } catch (_) {}

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) =>
              configurado ? const HomeScreen() : const OnboardingScreen(),
        ),
        (route) => false,
      );
    } else {
      setState(() {
        _cargando = false;
        _error = result.error;
      });
    }
  }

  Future<void> _registrar() async {
    final result = await AuthService().registrar(
      email: _email.text,
      password: _pass.text,
    );

    if (!mounted) return;

    if (!result.success) {
      setState(() {
        _cargando = false;
        _error = result.error ?? 'No se pudo crear la cuenta';
      });
      return;
    }

    // Cuenta creada. Algunos proyectos Supabase requieren confirmación
    // por email; en ese caso `signInWithPassword` fallará hasta que el
    // usuario confirme. Intentamos loguear inmediatamente para flujos
    // sin confirmación obligatoria.
    final loginResult = await AuthService().iniciarSesion(
      email: _email.text,
      password: _pass.text,
      mantenerSesion: _mantenerSesion,
    );

    if (!mounted) return;

    if (loginResult.success) {
      try {
        SyncService().iniciarEscuchaConectividad(() {});
      } catch (_) {}

      // Cuenta nueva → enviar al Onboarding para registrar datos
      // del prestamista. El OnboardingScreen detecta que ya hay un
      // usuario logueado y solo guarda los datos locales.
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const OnboardingScreen()),
        (route) => false,
      );
    } else {
      // Probablemente requiere confirmación por email
      setState(() {
        _cargando = false;
        _modoRegistro = false;
        _info =
            'Cuenta creada. Revisa tu email para confirmarla y luego inicia sesión.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final esRegistro = _modoRegistro;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(24, 48, 24, 40),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AndryPrestamosApp.verdeOscuro,
                      AndryPrestamosApp.verdePrincipal,
                    ],
                  ),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(32),
                    bottomRight: Radius.circular(32),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: const BoxDecoration(
                        color: AndryPrestamosApp.dorado,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        esRegistro ? Icons.person_add_alt_1 : Icons.cloud_sync,
                        color: const Color(0xFF1A6B2A),
                        size: 48,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      esRegistro ? 'Crear Cuenta' : 'Iniciar Sesión',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      esRegistro
                          ? 'Regístrate para sincronizar tus\ndatos en la nube'
                          : 'Accede desde cualquier teléfono\ncon tu email y contraseña',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tabs Login / Registro
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E3526),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            _buildTab(
                                texto: 'Iniciar Sesión',
                                activo: !esRegistro,
                                onTap: () {
                                  if (esRegistro) _cambiarModo();
                                }),
                            _buildTab(
                                texto: 'Crear Cuenta',
                                activo: esRegistro,
                                onTap: () {
                                  if (!esRegistro) _cambiarModo();
                                }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      if (_info != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AndryPrestamosApp.dorado
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: AndryPrestamosApp.dorado
                                    .withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline,
                                  color: AndryPrestamosApp.dorado, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _info!,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),

                      if (_error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AndryPrestamosApp.rojoMora
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: AndryPrestamosApp.rojoMora
                                    .withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: AndryPrestamosApp.rojoMora, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Requerido';
                          if (!v.contains('@')) return 'Email inválido';
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _pass,
                        obscureText: !_verPass,
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_verPass
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => _verPass = !_verPass),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Requerido';
                          if (v.length < 6) return 'Mínimo 6 caracteres';
                          return null;
                        },
                      ),
                      if (esRegistro) ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _passConfirm,
                          obscureText: !_verPass,
                          decoration: const InputDecoration(
                            labelText: 'Confirmar contraseña',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Requerido';
                            if (v != _pass.text) {
                              return 'Las contraseñas no coinciden';
                            }
                            return null;
                          },
                        ),
                      ],
                      const SizedBox(height: 16),

                      // Checkbox: Mantener sesión iniciada
                      InkWell(
                        onTap: () => setState(
                            () => _mantenerSesion = !_mantenerSesion),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding:
                              const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  value: _mantenerSesion,
                                  onChanged: (v) => setState(
                                      () => _mantenerSesion = v ?? true),
                                  activeColor:
                                      AndryPrestamosApp.verdeClaro,
                                  checkColor: Colors.white,
                                  side: const BorderSide(
                                      color: Colors.white54, width: 1.5),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Mantener sesión iniciada',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 34),
                        child: Text(
                          _mantenerSesion
                              ? 'No te pediremos iniciar sesión al abrir la app.'
                              : 'Se cerrará la sesión al cerrar la app.',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 11),
                        ),
                      ),

                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _cargando ? null : _submit,
                          icon: _cargando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation(
                                        Colors.white),
                                  ),
                                )
                              : Icon(esRegistro
                                  ? Icons.person_add_alt_1
                                  : Icons.login),
                          label: Text(
                            _cargando
                                ? (esRegistro
                                    ? 'Creando cuenta...'
                                    : 'Iniciando sesión...')
                                : (esRegistro
                                    ? 'Crear Cuenta'
                                    : 'Iniciar Sesión'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: TextButton(
                          onPressed: _cargando ? null : _cambiarModo,
                          child: Text(
                            esRegistro
                                ? '¿Ya tienes cuenta? Inicia sesión'
                                : '¿No tienes cuenta? Regístrate',
                            style: const TextStyle(
                              color: AndryPrestamosApp.dorado,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AndryPrestamosApp.dorado
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AndryPrestamosApp.dorado
                                  .withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline,
                                color: AndryPrestamosApp.dorado, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                esRegistro
                                    ? 'Después de crear tu cuenta podrás registrar los datos del prestamista (nombre, cédula, capital inicial, etc.).'
                                    : 'Usa el email y contraseña que registraste anteriormente. Tus datos se descargarán automáticamente.',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.white60),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTab({
    required String texto,
    required bool activo,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: activo
                ? AndryPrestamosApp.verdePrincipal
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              texto,
              style: TextStyle(
                color: activo ? Colors.white : Colors.white60,
                fontWeight: activo ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
