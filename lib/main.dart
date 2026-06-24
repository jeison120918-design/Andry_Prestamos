import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/splash_screen.dart';
import 'services/supabase_config.dart';

/// Bandera global que indica si Supabase fue inicializado correctamente.
/// Se consulta desde otras pantallas (auth_service, sync_service) para no
/// reventar la app si las credenciales son inválidas o no hay red.
bool supabaseListo = false;
String? supabaseErrorInicial;

void main() {
  // ──────────────────────────────────────────────────────────────
  // FIX CRÍTICO: capturar TODAS las excepciones que ocurran durante
  // la inicialización (Supabase, intl, etc.) para que la app
  // siempre llegue a `runApp(...)`. Antes, una sola excepción en
  // main() dejaba al dispositivo Android con la pantalla en blanco
  // de forma permanente.
  // ──────────────────────────────────────────────────────────────
  runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // Reportar errores del framework sin matar la app
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      debugPrint('FlutterError capturado: ${details.exceptionAsString()}');
    };

    // 1) Formato de fechas en español (no bloquear si falla)
    try {
      await initializeDateFormatting('es', null);
    } catch (e) {
      debugPrint('initializeDateFormatting falló: $e');
    }

    // 2) Inicializar Supabase de forma segura. Si las credenciales
    //    no están configuradas o no hay red, la app igual abre y
    //    muestra un mensaje claro en lugar de pantalla blanca.
    if (SupabaseConfig.sonPlaceholders) {
      supabaseErrorInicial =
          'Credenciales de Supabase sin configurar. La app funcionará en modo local. '
          'Edita lib/services/supabase_config.dart para habilitar la nube.';
      debugPrint(supabaseErrorInicial);
    } else {
      try {
        await Supabase.initialize(
          url: SupabaseConfig.supabaseUrl,
          anonKey: SupabaseConfig.supabaseAnonKey,
          debug: false,
        ).timeout(const Duration(seconds: 10));
        supabaseListo = true;
      } catch (e) {
        supabaseErrorInicial = 'No se pudo conectar a Supabase: $e';
        debugPrint(supabaseErrorInicial);
        // NO relanzar: continuar con la app
      }
    }

    runApp(const AndryPrestamosApp());
  }, (error, stack) {
    debugPrint('Error no capturado en zona principal: $error\n$stack');
  });
}

class AndryPrestamosApp extends StatelessWidget {
  const AndryPrestamosApp({super.key});

  // Paleta de colores
  static const Color verdePrincipal = Color(0xFF1A6B2A);
  static const Color verdeOscuro = Color(0xFF0D1F12);
  static const Color verdeClaro = Color(0xFF43A047);
  static const Color dorado = Color(0xFFFFC107);
  static const Color doradoOscuro = Color(0xFFFFA000);
  static const Color rojoMora = Color(0xFFD32F2F);
  static const Color naranjaAlerta = Color(0xFFFB8C00);

  static const String nombreNegocio = 'Andry Prestamos';
  static const String telefonoDueno = '829-796-4283';

  static const String creadorSistema = 'J.F.B SYSTEM';
  static const String creadorTelefono = '809-798-3301';
  static String get creadorFirma => '$creadorSistema - $creadorTelefono';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Andry Prestamos',
      debugShowCheckedModeBanner: false,
      // FIX: builder garantiza que cualquier error de widget muestre
      // un mensaje legible en pantalla y no quede el dispositivo en blanco.
      builder: (context, child) {
        ErrorWidget.builder = (FlutterErrorDetails details) {
          return Material(
            color: const Color(0xFF0D1F12),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        color: Color(0xFFFFC107), size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'Ocurrió un error en la pantalla',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      kReleaseMode
                          ? 'Intenta volver atrás o reiniciar la app.'
                          : details.exceptionAsString(),
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          );
        };
        return child ?? const SizedBox.shrink();
      },
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: verdePrincipal,
          brightness: Brightness.dark,
          primary: verdePrincipal,
          secondary: dorado,
          surface: const Color(0xFF0D1F12),
        ),
        scaffoldBackgroundColor: const Color(0xFF0D1F12),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0D1F12),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF152A1A),
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: dorado,
          foregroundColor: Colors.black87,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: verdePrincipal,
            foregroundColor: Colors.white,
            padding:
                const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                BorderSide(color: Colors.white.withValues(alpha: 0.15)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: verdePrincipal, width: 2),
          ),
          filled: true,
          fillColor: const Color(0xFF1E3526),
          labelStyle: const TextStyle(color: Colors.white54),
        ),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: Colors.white70),
          bodyLarge: TextStyle(color: Colors.white),
          titleMedium: TextStyle(
              color: Colors.white, fontWeight: FontWeight.w600),
        ),
        dividerColor: Colors.white12,
        iconTheme: const IconThemeData(color: Colors.white70),
      ),
      home: const SplashScreen(),
    );
  }
}
