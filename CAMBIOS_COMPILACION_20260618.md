# Correcciones de compilación aplicadas

## Problemas resueltos
1. Se reconstruyó la carpeta `android/` como proyecto Flutter Android completo.
2. Se añadieron los archivos de Gradle y el wrapper necesarios para compilar en CI/CD y en Codemagic.
3. Se añadió `MainActivity.kt` y los recursos Android faltantes (styles, launcher, splash e iconos).
4. Se corrigió `AndroidManifest.xml`: el bloque `<queries>` fue movido al nivel correcto bajo `<manifest>`.
5. Se migró `ThemeData.cardTheme` a `CardThemeData` para compatibilidad con Flutter estable reciente.
6. Se sustituyó `esc_pos_utils` por `esc_pos_utils_plus` para mejorar compatibilidad con Flutter/Dart actuales y con `print_bluetooth_thermal`.
7. Se añadió `analysis_options.yaml`.

## Compilación esperada
```bash
flutter pub get
flutter build apk --release
```

## Nota
Si Codemagic sigue mostrando un error, asegúrate de que el flujo use Flutter estable reciente y Java 17.
