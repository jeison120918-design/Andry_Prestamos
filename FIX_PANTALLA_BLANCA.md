# Corrección: pantalla en blanco / app congelada en Android

## Causa raíz

La aplicación quedaba **bloqueada en una pantalla blanca** al iniciarse en
dispositivos Android por una cadena de problemas que se desencadenaban antes
de que Flutter llegara a pintar la primera pantalla. Resumen:

1. **`main.dart` llamaba `Supabase.initialize(...)` sin `try/catch`.**
   Si las credenciales de `supabase_config.dart` eran las plantilla
   (`https://TU_PROJECT_ID.supabase.co`), o el dispositivo arrancaba sin
   internet, la excepción mataba `main()` antes de `runApp()`. Resultado:
   el dispositivo se queda mostrando el *splash nativo* del sistema y la
   app nunca arranca.

2. **El `assert(!sonPlaceholders, ...)` solo se ejecuta en debug.**
   En el APK release ese assert se elimina, así que el error de
   "credenciales sin configurar" no era visible — la app simplemente
   crasheaba en silencio al iniciar.

3. **`SplashScreen._decidirRuta()` no tenía manejo de errores.**
   Si SQLite tardaba o Supabase fallaba, la pantalla con el spinner
   dorado se quedaba ahí indefinidamente porque nunca llegaba a
   ejecutar `Navigator.pushReplacement(...)`.

4. **`AuthService` accedía a `Supabase.instance.client` directamente.**
   Si Supabase no estaba inicializado, cualquier consulta al cliente
   lanzaba excepción no capturada.

5. **El `launch_background.xml` tenía una capa blanca como fondo.**
   El "splash nativo" que Android muestra ANTES de que Flutter cargue
   estaba en blanco — exactamente la pantalla blanca que reportaba el
   usuario cuando la app crasheaba al iniciar.

6. **`login_screen.dart` hacía `await SyncService().sincronizar()` y
   `await DBHelper().sincronizarDesdeNube()` sin timeout.** Si la red
   no respondía, la app se congelaba indefinidamente tras hacer login
   sin posibilidad de continuar.

## Archivos modificados

| Archivo | Cambio |
|---------|--------|
| `lib/main.dart` | `main()` ahora se ejecuta dentro de `runZonedGuarded`; `Supabase.initialize` envuelto en `try/catch` con timeout de 10 s; agregada bandera global `supabaseListo`; `ErrorWidget.builder` personalizado para mostrar errores legibles en lugar de pantalla blanca. |
| `lib/services/supabase_config.dart` | `sonPlaceholders` también verifica strings vacíos; documentación actualizada (ya no es bloqueante). |
| `lib/services/auth_service.dart` | Acceso seguro al cliente Supabase (`_client` puede ser null sin tirar excepción); cada método devuelve un error legible si la nube no está disponible. |
| `lib/services/sync_service.dart` | Mismo patrón de acceso seguro; **timeouts** en todas las llamadas a Supabase (5/15/20 s); `iniciarEscuchaConectividad` ya no genera múltiples suscripciones al volver a llamarse y captura errores. |
| `lib/database/db_helper.dart` | `sincronizarDesdeNube()` envuelta en try/catch — nunca propaga excepciones al UI. |
| `lib/screens/splash_screen.dart` | `_decidirRuta()` con try/catch global + **timeout en SQLite** (8 s) + bandera `_navegoYa` para evitar doble navegación + UI de fallback con botón **"Continuar"** que abre la app en modo local si todo falla. |
| `lib/screens/login_screen.dart` | Sincronización tras login con **timeout** de 15 s — si la nube no responde, igual se entra a la app. |
| `android/app/src/main/res/drawable/launch_background.xml` | Removida la capa blanca; ahora usa el verde oscuro `@color/launchBackground`. |
| `android/app/src/main/res/drawable-v21/launch_background.xml` | Igual. |
| `android/app/src/main/res/values/colors.xml` | Agregado `launchBackground = #0D1F12` (verde oscuro de la marca). |
| `android/app/src/main/res/values/styles.xml` | `NormalTheme` con `windowBackground` en verde oscuro (antes era blanco residual). |
| `android/app/src/main/res/values-night/styles.xml` | Igual. |

## Cómo probar

```bash
flutter clean
flutter pub get
flutter build apk --release
```

Resultados esperados:

- **Sin credenciales Supabase**: la app abre normal en modo local (SQLite),
  no se queda en blanco.
- **Con red caída**: el splash espera máximo 8 s y luego entra al
  onboarding/login normalmente.
- **Con credenciales correctas y red OK**: comportamiento idéntico al
  anterior.
- **Si algo realmente falla** (rarísimo): se muestra una pantalla con
  ícono de advertencia y botón "Continuar" para entrar en modo local —
  jamás se queda en blanco.

## Notas

- Si quieres habilitar la nube, edita `lib/services/supabase_config.dart`
  con tu `url` y `anonKey` reales de https://supabase.com — el resto
  funciona automáticamente.
- No se cambió ninguna lógica de negocio (préstamos, cuotas, pagos,
  impresión, dashboard) — solo se endureció el arranque y los puntos
  donde la red podía colgar la UI.
