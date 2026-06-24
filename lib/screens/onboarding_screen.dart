import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../main.dart';
import '../models/prestamista.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import 'home_screen.dart';

/// Pantalla de configuracion inicial con registro en Supabase.
/// Agrega email + contraseña para poder iniciar sesión desde otro telefono.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _cedula = TextEditingController();
  final _telefono = TextEditingController();
  final _direccion = TextEditingController();
  final _capital = TextEditingController(text: '0');
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPass = TextEditingController();
  bool _guardando = false;
  bool _verPass = false;
  String? _error;

  /// Si el usuario llegó al onboarding ya logueado (porque se
  /// registró desde la pantalla de Login), saltamos el paso de
  /// crear cuenta y solo guardamos los datos del prestamista.
  bool get _yaLogueado => AuthService().isLoggedIn;

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() { _guardando = true; _error = null; });

    String? userId;

    if (_yaLogueado) {
      // Ya hay sesión activa (registro hecho desde LoginScreen)
      userId = AuthService().currentUserId;
    } else {
      // 1. Registrar en Supabase Auth
      final authResult = await AuthService().registrar(
        email: _email.text.trim(),
        password: _password.text,
      );

      if (!authResult.success) {
        if (!mounted) return;
        setState(() {
          _guardando = false;
          _error = authResult.error ?? 'Error al crear la cuenta';
        });
        return;
      }
      userId = authResult.user?.id;
    }

    // 2. Guardar datos del prestamista en SQLite local
    final p = Prestamista(
      nombre: _nombre.text.trim(),
      cedula: _cedula.text.trim(),
      telefono: _telefono.text.trim(),
      direccion: _direccion.text.trim(),
      capitalInicial: double.tryParse(_capital.text) ?? 0,
      fechaRegistro: DateTime.now().toIso8601String(),
      userId: userId,
    );
    await DBHelper().insertPrestamista(p);

    // 3. Sincronizar a la nube inmediatamente
    SyncService().sincronizar();
    SyncService().iniciarEscuchaConectividad(() {});

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Cabecera con gradiente
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 36),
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
                    bottomLeft: Radius.circular(28),
                    bottomRight: Radius.circular(28),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: const BoxDecoration(
                        color: AndryPrestamosApp.dorado,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person_pin,
                          color: Color(0xFF66BB6A), size: 56),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Bienvenido a Andry Prestamos',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Configura tu cuenta para acceder desde\ncualquier teléfono con tus datos.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AndryPrestamosApp.rojoMora.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: AndryPrestamosApp.rojoMora.withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: AndryPrestamosApp.rojoMora, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(_error!,
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 13)),
                              ),
                            ],
                          ),
                        ),

                      // ── Sección: Datos personales ──
                      _seccionHeader('Datos del prestamista', Icons.person),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _nombre,
                        decoration: const InputDecoration(
                          labelText: 'Nombre completo *',
                          prefixIcon: Icon(Icons.person),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _cedula,
                        decoration: const InputDecoration(
                          labelText: 'Cédula',
                          prefixIcon: Icon(Icons.badge),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _telefono,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono *',
                          prefixIcon: Icon(Icons.phone),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _direccion,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Dirección',
                          prefixIcon: Icon(Icons.location_on),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _capital,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Capital inicial (RD\$)',
                          prefixIcon: Icon(Icons.attach_money),
                          helperText: 'Monto con el que inicias tu negocio',
                        ),
                      ),

                      const SizedBox(height: 28),

                      // ── Sección: Cuenta de acceso (solo si NO está logueado) ──
                      if (!_yaLogueado) ...[
                      _seccionHeader('Cuenta de acceso en la nube', Icons.cloud),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AndryPrestamosApp.dorado.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: AndryPrestamosApp.dorado.withValues(alpha: 0.3)),
                        ),
                        child: const Text(
                          '⚡ Con estos datos podrás iniciar sesión en otro teléfono y tener todos tus préstamos sincronizados.',
                          style: TextStyle(fontSize: 12, color: Colors.white60),
                        ),
                      ),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Email *',
                          prefixIcon: Icon(Icons.email_outlined),
                          helperText: 'Usarás este email para iniciar sesión',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Requerido';
                          if (!v.contains('@')) return 'Email inválido';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: !_verPass,
                        decoration: InputDecoration(
                          labelText: 'Contraseña *',
                          prefixIcon: const Icon(Icons.lock_outline),
                          helperText: 'Mínimo 6 caracteres',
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
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _confirmPass,
                        obscureText: !_verPass,
                        decoration: const InputDecoration(
                          labelText: 'Confirmar contraseña *',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Requerido';
                          if (v != _password.text) return 'Las contraseñas no coinciden';
                          return null;
                        },
                      ),
                      ], // fin if (!_yaLogueado)

                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _guardando ? null : _guardar,
                          icon: _guardando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation(
                                        Colors.white),
                                  ),
                                )
                              : const Icon(Icons.check_circle),
                          label: Text(_guardando
                              ? (_yaLogueado ? 'Guardando...' : 'Creando cuenta...')
                              : (_yaLogueado ? 'Guardar y comenzar' : 'Crear cuenta y comenzar')),
                        ),
                      ),
                      const SizedBox(height: 16),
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

  Widget _seccionHeader(String titulo, IconData icono) {
    return Row(
      children: [
        Icon(icono, color: const Color(0xFF66BB6A), size: 18),
        const SizedBox(width: 8),
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Color(0xFF66BB6A),
          ),
        ),
      ],
    );
  }
}
