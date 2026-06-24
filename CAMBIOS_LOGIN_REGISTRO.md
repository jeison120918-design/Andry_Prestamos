# Cambios aplicados — Login + Registro + "Mantener sesión iniciada"

## Resumen

La pantalla de Login ahora funciona como punto de entrada completo
para autenticación: permite **iniciar sesión** en una cuenta ya
creada **o registrarse** sin tener que pasar por el Onboarding, y
ofrece la opción **"Mantener sesión iniciada"** para que el usuario
no tenga que loguearse cada vez que abre la app.

## Archivos modificados

### 1. `lib/services/auth_service.dart`
- Nueva preferencia persistente `mantener_sesion_iniciada` guardada
  en `SharedPreferences`.
- Métodos nuevos:
  - `getMantenerSesion()` → lee la preferencia (default `true`).
  - `setMantenerSesion(bool)` → guarda la preferencia.
  - `aplicarPoliticaMantenerSesion()` → si el usuario optó por NO
    mantener la sesión, cierra cualquier sesión restaurada por el
    SDK al abrir la app.
- `iniciarSesion()` ahora acepta el parámetro `mantenerSesion`.

### 2. `lib/screens/splash_screen.dart`
- Antes de decidir la ruta, llama a
  `AuthService().aplicarPoliticaMantenerSesion()` con timeout de 5s.
- Si el usuario había desactivado "mantener sesión", se cierra la
  sesión restaurada y el splash navega al `LoginScreen`.

### 3. `lib/screens/login_screen.dart` (rediseñado)
- **Dos modos en la misma pantalla**: "Iniciar Sesión" y "Crear
  Cuenta", con un selector tipo pestañas en la parte superior.
- **Registro desde el propio Login**:
  - Pide email, contraseña y confirmación.
  - Crea la cuenta en Supabase Auth, hace login automático y
    redirige al Onboarding para completar los datos del prestamista.
  - Si Supabase exige confirmación por email, muestra el aviso y
    deja al usuario en modo Login.
- **Checkbox "Mantener sesión iniciada"**:
  - Está marcado por defecto.
  - El valor se persiste y se respeta tanto en logins como en
    registros.
  - Texto auxiliar explicando el comportamiento.
- **Navegación inteligente tras login**: si ya hay datos de
  prestamista locales va a `HomeScreen`; si no, a `OnboardingScreen`.

### 4. `lib/screens/onboarding_screen.dart`
- Detecta automáticamente si el usuario llegó **ya logueado**
  (porque se registró desde el LoginScreen).
- En ese caso:
  - Oculta los campos de Email / Contraseña / Confirmar contraseña.
  - No vuelve a intentar registrar en Supabase Auth (reutiliza la
    sesión existente).
  - El botón cambia su texto a "Guardar y comenzar".

## Flujos resultantes

### Usuario nuevo
1. Abre la app → Splash → **LoginScreen**.
2. Pulsa "Crear Cuenta", introduce email + contraseña + confirmación.
3. Marca/desmarca "Mantener sesión iniciada".
4. La cuenta se crea en Supabase y se inicia sesión.
5. Pasa al **OnboardingScreen** (sin pedir email/pass otra vez)
   para registrar nombre, cédula, capital inicial, etc.
6. Entra al HomeScreen.

### Usuario que ya tiene cuenta (otro teléfono / reinstalación)
1. Abre la app → Splash → **LoginScreen** (modo Iniciar Sesión).
2. Introduce email + contraseña.
3. Marca/desmarca "Mantener sesión iniciada".
4. Se sincronizan los datos desde la nube.
5. Entra al HomeScreen.

### Cerrar sesión (desde Configuración)
1. Toca "Cerrar sesión".
2. Confirma.
3. Sale al LoginScreen con los campos vacíos.
4. La próxima vez que abra la app verá el LoginScreen.

### "Mantener sesión iniciada" desactivado
- Al cerrar la app y volver a abrirla, el SplashScreen detecta la
  preferencia, cierra la sesión que el SDK restauró y muestra el
  LoginScreen.

## Dependencias
Todas las dependencias necesarias (`shared_preferences`,
`supabase_flutter`) ya estaban declaradas en `pubspec.yaml`. No hace
falta `flutter pub get` adicional respecto a la versión anterior.
