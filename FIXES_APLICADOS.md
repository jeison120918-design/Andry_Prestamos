# Correcciones aplicadas — andry_prestamos (v2 — build 2 de Codemagic)

## Errores resueltos en esta ronda

### 1. Gradle 8.10.2 → mínimo requerido ahora es 8.14.0
**Archivo:** `android/gradle/wrapper/gradle-wrapper.properties`
- `gradle-8.10.2` → `gradle-8.14.1`

### 2. AGP 8.7.3 → mínimo requerido es 8.9.1 (necesario para androidx.core 1.17 y androidx.browser 1.9)
**Archivo:** `android/settings.gradle`
- `com.android.application` `8.7.3` → `8.11.1`

### 3. Kotlin 1.9.24 / 2.0.0 → mínimo requerido es 2.2.20
**Archivo:** `android/settings.gradle`
- `org.jetbrains.kotlin.android` `1.9.24` → `2.2.20`

### 4. compileSdk 35 → requerido 36 (sqflite, url_launcher, androidx.core 1.17, androidx.browser 1.9)
**Archivo:** `android/app/build.gradle`
- `compileSdk = 35` → `compileSdk = 36`
- `targetSdk = 35` → `targetSdk = 36`

### 5. Warning KGP no fatal (print_bluetooth_thermal, share_plus)
**Archivo:** `android/gradle.properties`
- Añadido `kotlin.native.ignoreIncorrectDependencies=true`
- Estos warnings NO bloquean la compilación actualmente; son avisos de deprecación futura.

## Advertencias restantes NO bloqueantes
- `share_plus` y `print_bluetooth_thermal` aplican KGP manualmente → warning solo, no error.
- Versiones más nuevas de `flutter_lints`, `lints`, `meta`, `qr`, `vector_math` disponibles → no bloquean.

## Compilar en Codemagic
```bash
flutter clean
flutter pub get
flutter build apk --debug
# o release:
flutter build apk --release
flutter build appbundle --release
```

## Error de entorno NO corregible desde el proyecto
```
/Users/builder/clone/android/gradlew: line 165: /Applications/Android: No such file or directory
```
→ Problema de `ANDROID_HOME` mal configurado en el runner de Codemagic (path con espacio).
→ Configurar en Codemagic → Environment Variables:
  `ANDROID_HOME = /usr/local/share/android-sdk`  (o la ruta real del runner)
