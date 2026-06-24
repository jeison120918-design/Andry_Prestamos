import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart' show supabaseListo;

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  /// Clave en SharedPreferences que indica si el usuario
  /// pidió mantener la sesión iniciada entre aperturas de la app.
  static const String _kMantenerSesion = 'mantener_sesion_iniciada';

  /// Acceso seguro al cliente: si Supabase no está inicializado,
  /// devuelve null en lugar de lanzar excepción (lo que dejaba la
  /// app en pantalla blanca en dispositivos sin red al arrancar).
  SupabaseClient? get _client {
    if (!supabaseListo) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Usuario actual autenticado
  User? get currentUser => _client?.auth.currentUser;
  String? get currentUserId => _client?.auth.currentUser?.id;
  bool get isLoggedIn => currentUser != null;

  /// Stream de cambios de auth (vacío si Supabase no está listo)
  Stream<AuthState> get authStateChanges =>
      _client?.auth.onAuthStateChange ?? const Stream<AuthState>.empty();

  // ──────────────────────────────────────────────────────────────
  // PREFERENCIA: "Mantener sesión iniciada"
  // ──────────────────────────────────────────────────────────────

  /// Lee la preferencia. Si nunca fue establecida, por defecto `true`
  /// (mejor experiencia para el usuario común: no tener que loguearse
  /// cada vez que abre la app).
  Future<bool> getMantenerSesion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_kMantenerSesion) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Guarda la preferencia.
  Future<void> setMantenerSesion(bool valor) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kMantenerSesion, valor);
    } catch (_) {}
  }

  /// Si el usuario NO quiere mantener la sesión, hay que cerrarla al
  /// abrir la app para forzar el login. Se llama desde el SplashScreen.
  Future<void> aplicarPoliticaMantenerSesion() async {
    final mantener = await getMantenerSesion();
    if (!mantener && isLoggedIn) {
      await cerrarSesion();
    }
  }

  // ──────────────────────────────────────────────────────────────
  // AUTH
  // ──────────────────────────────────────────────────────────────

  /// Registrar nuevo usuario con email y contraseña
  Future<AuthResult> registrar({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      return AuthResult(
          success: false,
          error: 'Servicio en la nube no disponible. Verifica tu conexión.');
    }
    try {
      final res = await client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
      );
      if (res.user != null) {
        return AuthResult(success: true, user: res.user);
      }
      return AuthResult(success: false, error: 'No se pudo crear la cuenta');
    } on AuthException catch (e) {
      return AuthResult(success: false, error: _traducirError(e.message));
    } catch (e) {
      return AuthResult(success: false, error: 'Error: $e');
    }
  }

  /// Iniciar sesion con email y contraseña.
  /// [mantenerSesion]: si es false, al cerrar la app y reabrirla NO
  /// se restaurará la sesión automáticamente.
  Future<AuthResult> iniciarSesion({
    required String email,
    required String password,
    bool mantenerSesion = true,
  }) async {
    final client = _client;
    if (client == null) {
      return AuthResult(
          success: false,
          error: 'Servicio en la nube no disponible. Verifica tu conexión.');
    }
    try {
      final res = await client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      if (res.user != null) {
        // Guardar la preferencia del usuario
        await setMantenerSesion(mantenerSesion);
        return AuthResult(success: true, user: res.user);
      }
      return AuthResult(success: false, error: 'Credenciales incorrectas');
    } on AuthException catch (e) {
      return AuthResult(success: false, error: _traducirError(e.message));
    } catch (e) {
      return AuthResult(success: false, error: 'Sin conexión a internet');
    }
  }

  /// Cerrar sesion. Además limpia la preferencia "mantener sesión"
  /// para que la próxima vez el usuario tenga que volver a iniciar
  /// sesión de manera explícita.
  Future<void> cerrarSesion() async {
    try {
      await _client?.auth.signOut();
    } catch (_) {}
    // No borramos la preferencia para conservar la última elección
    // del usuario; si quiere que NO se mantenga, esa decisión se
    // respeta al volver a entrar. Si la quería en true, igual tendrá
    // que loguearse de nuevo porque la sesión ya fue cerrada.
  }

  String _traducirError(String msg) {
    if (msg.contains('Invalid login credentials')) {
      return 'Email o contraseña incorrectos';
    }
    if (msg.contains('Email not confirmed')) {
      return 'Confirma tu email antes de iniciar sesión';
    }
    if (msg.contains('User already registered')) {
      return 'Este email ya está registrado';
    }
    if (msg.contains('Password should be at least')) {
      return 'La contraseña debe tener al menos 6 caracteres';
    }
    if (msg.contains('Unable to validate email')) {
      return 'Email inválido';
    }
    return msg;
  }
}

class AuthResult {
  final bool success;
  final User? user;
  final String? error;

  AuthResult({required this.success, this.user, this.error});
}
