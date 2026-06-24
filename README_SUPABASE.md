# Andry Prestamos v5 — Supabase Sync

## ¿Qué hay de nuevo en esta versión?

| Función | Estado |
|---|---|
| Login con email + contraseña | ✅ |
| Registro en primer teléfono | ✅ |
| Inicio de sesión en segundo teléfono | ✅ |
| Sincronización automática al conectar WiFi | ✅ |
| Cola offline (funciona sin internet) | ✅ |
| Fusión de montos si hay conflicto | ✅ |
| Seguridad: cada usuario ve solo sus datos (RLS) | ✅ |

---

## PASO 1 — Crear tu proyecto Supabase (gratis)

1. Ve a **https://supabase.com** y crea una cuenta gratuita.
2. Haz clic en **"New Project"**.
3. Ponle un nombre (ej: `andry-prestamos`), elige región más cercana y una contraseña de base de datos.
4. Espera ~2 minutos a que se cree el proyecto.

---

## PASO 2 — Ejecutar el script SQL

1. En tu proyecto Supabase, ve al panel izquierdo → **SQL Editor**.
2. Haz clic en **"New query"**.
3. Copia y pega todo el contenido del archivo **`SUPABASE_SETUP.sql`**.
4. Haz clic en **"Run"** (▶).
5. Deberías ver: `Success. No rows returned`.

---

## PASO 3 — Copiar tus credenciales

1. En tu proyecto Supabase → **Project Settings** → **API**.
2. Copia:
   - **Project URL** → `https://XXXXXXXXXXXX.supabase.co`
   - **anon public** key → la clave larga que empieza con `eyJ...`

3. Abre el archivo: `lib/services/supabase_config.dart`
4. Reemplaza los valores:

```dart
static const String supabaseUrl = 'https://TU_PROJECT_ID.supabase.co';
static const String supabaseAnonKey = 'TU_ANON_KEY_AQUI';
```

---

## PASO 4 — Compilar en Android Studio

```bash
flutter pub get
flutter build apk --release
```

O abre el proyecto en Android Studio → Build → Generate Signed APK.

---

## Cómo funciona la sincronización

### Primer teléfono (registro)
1. Abre la app → pantalla de bienvenida.
2. Llena tus datos + **email** y **contraseña nueva**.
3. Se crea tu cuenta en Supabase.
4. Todo lo que registres se sube automáticamente cuando hay internet.

### Segundo teléfono (login)
1. Instala la app en el segundo teléfono.
2. En la pantalla de login, ingresa el **mismo email y contraseña**.
3. La app descarga todos tus datos desde la nube.
4. A partir de ahí, ambos teléfonos se sincronizan automáticamente.

### Trabajar sin internet
- La app funciona **100% offline** con SQLite local.
- Todos los cambios se guardan en una **cola offline**.
- Al reconectarte, se sincronizan automáticamente.

### Conflictos (mismo dato editado en 2 teléfonos)
- **Montos de cuotas**: se toma el **mayor** (beneficio al prestamista).
- **Estado de cuota pagada**: si cualquier teléfono dice "pagada", queda pagada.
- **Nuevos pagos**: se suman (fusión automática).

---

## Estructura de archivos nuevos

```
lib/
  services/
    supabase_config.dart   ← ⚡ EDITA ESTO con tus credenciales
    auth_service.dart      ← Login/Registro/Logout
    sync_service.dart      ← Cola offline + sync con Supabase
  screens/
    login_screen.dart      ← Pantalla de login (segundo teléfono)
  widgets/
    sync_status_widget.dart ← Indicador de sync en la app
SUPABASE_SETUP.sql         ← Script SQL para Supabase
```

---

## Soporte
**J.F.B SYSTEM** — 809-798-3301
