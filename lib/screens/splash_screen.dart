import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../main.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _scaleCtrl;
  late AnimationController _fadeCtrl;
  late Animation<double> _scale;
  late Animation<double> _fade;

  String? _errorMsg;
  bool _navegoYa = false;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fadeCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _scale =
        CurvedAnimation(parent: _scaleCtrl, curve: Curves.elasticOut);
    _fade = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeIn);
    _scaleCtrl.forward();
    Future.delayed(
        const Duration(milliseconds: 300), () => _fadeCtrl.forward());
    _decidirRuta();
  }

  @override
  void dispose() {
    _scaleCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  /// Navega a una pantalla destino. Se asegura de hacerlo una sola vez.
  void _ir(Widget destino) {
    if (!mounted || _navegoYa) return;
    _navegoYa = true;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => destino,
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  Future<void> _decidirRuta() async {
    // FIX: envolver TODO en try/catch + timeout. Antes, cualquier
    // excepción dejaba el splash congelado sin navegar y la app
    // se veía como "pantalla en blanco".
    try {
      await Future.delayed(const Duration(milliseconds: 2200));
      if (!mounted) return;

      final auth = AuthService();

      // Respetar la preferencia "mantener sesión iniciada":
      // si el usuario la desactivó, cerramos cualquier sesión que el
      // SDK haya restaurado automáticamente, de modo que vea el login.
      try {
        await auth
            .aplicarPoliticaMantenerSesion()
            .timeout(const Duration(seconds: 5));
      } catch (_) {}

      final bool logueado = auth.isLoggedIn; // seguro aunque Supabase falle

      // hayPrestamistaConfigurado SIEMPRE debe responder local (SQLite).
      // Le ponemos timeout por si SQLite se traba al abrir la BD.
      final bool configurado = await DBHelper()
          .hayPrestamistaConfigurado()
          .timeout(const Duration(seconds: 8), onTimeout: () => false);

      if (!mounted) return;

      if (logueado) {
        // Sincronización en background (no bloquea navegación).
        // Cualquier error se ignora para no congelar al usuario.
        // ignore: discarded_futures
        SyncService().sincronizar().then((_) {
          // ignore: discarded_futures
          DBHelper().sincronizarDesdeNube();
        }).catchError((_) {});

        try {
          SyncService().iniciarEscuchaConectividad(() {
            if (mounted) setState(() {});
          });
        } catch (_) {}

        _ir(configurado ? const HomeScreen() : const OnboardingScreen());
      } else {
        if (configurado) {
          // Hay datos locales pero no hay sesión → login
          _ir(const LoginScreen());
        } else {
          // App nueva → onboarding
          _ir(const OnboardingScreen());
        }
      }
    } catch (e, st) {
      debugPrint('Error en SplashScreen._decidirRuta: $e\n$st');
      if (!mounted) return;
      setState(() {
        _errorMsg =
            'No se pudo iniciar la app correctamente.\nToca "Continuar" para abrir en modo local.';
      });
    }
  }

  /// Fallback: si todo lo demás falla, abrir igualmente la app
  /// en su pantalla más segura (Onboarding) para que el usuario
  /// no quede atrapado en una pantalla blanca.
  void _continuarEnModoLocal() {
    _ir(const OnboardingScreen());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1F12),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ScaleTransition(
              scale: _scale,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [
                      AndryPrestamosApp.dorado,
                      AndryPrestamosApp.doradoOscuro
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AndryPrestamosApp.dorado.withValues(alpha: 0.5),
                      blurRadius: 30,
                      spreadRadius: 8,
                    )
                  ],
                ),
                child: const Icon(Icons.account_balance_wallet,
                    color: Color(0xFF0D1F12), size: 60),
              ),
            ),
            const SizedBox(height: 28),
            FadeTransition(
              opacity: _fade,
              child: Column(
                children: [
                  const Text('ANDRY',
                      style: TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.bold,
                        color: AndryPrestamosApp.dorado,
                        letterSpacing: 6,
                      )),
                  const Text('PRÉSTAMOS',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w300,
                        color: Colors.white70,
                        letterSpacing: 8,
                      )),
                  const SizedBox(height: 60),
                  if (_errorMsg == null)
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            AndryPrestamosApp.dorado),
                        backgroundColor:
                            AndryPrestamosApp.dorado.withValues(alpha: 0.15),
                        strokeWidth: 3,
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: AndryPrestamosApp.dorado, size: 36),
                          const SizedBox(height: 12),
                          Text(
                            _errorMsg!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _continuarEnModoLocal,
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Continuar'),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 40),
                  Text(AndryPrestamosApp.telefonoDueno,
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 14)),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 7),
                    decoration: BoxDecoration(
                      border: Border.all(
                          color:
                              AndryPrestamosApp.dorado.withValues(alpha: 0.3)),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      AndryPrestamosApp.creadorFirma,
                      style: const TextStyle(
                        color: AndryPrestamosApp.dorado,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
