# Andry Prestamos · v2.1 — Recibos, impresión Bluetooth y marca del creador

Esta actualización agrega:

## 1. Recibos de pago generables y enviables
- Cada vez que se registra un pago, el sistema **inserta el pago en la base de
  datos y obtiene su ID** (número de recibo).
- Inmediatamente después aparece un **bottom-sheet** con las opciones:
  1. **Imprimir en impresora Bluetooth** (térmica POS).
  2. **Enviar por WhatsApp** (recibo en texto al teléfono del cliente).
  3. **Compartir / Enviar como PDF** (archivo `.pdf` adjunto, listo para
     WhatsApp, correo, drive, etc.).
  4. **Vista previa / Imprimir PDF** (abre el diálogo nativo del sistema,
     permite imprimir en cualquier otra impresora o guardar como PDF).
- En el cronograma de cada préstamo, cada cuota ahora tiene un nuevo botón
  **"recibo"** (📜) que muestra **todos los pagos previamente registrados** en
  esa cuota y permite re-imprimir/re-enviar cualquier recibo histórico.

El recibo contiene:
- Nombre y teléfono del negocio (prestamista).
- Número de recibo, fecha, datos del cliente.
- Préstamo #, cuota # / total, modalidad, fecha de vencimiento.
- Desglose: capital cuota + mora/penalidad → **TOTAL PAGADO**.
- Estado de la cuota (PAGADA / PARCIAL) y saldo restante del préstamo.
- Observaciones del cobrador.
- **Firma del sistema: `J.F.B SYSTEM - 809-798-3301`**.

## 2. Impresión en impresora térmica Bluetooth
- Nueva pantalla **"Impresora Bluetooth"** accesible desde:
  - El home (tarjeta "Impresora · Bluetooth térmica").
  - Configuración → "Impresora Bluetooth".
- La pantalla permite:
  - Solicitar permisos de Bluetooth (Android 12+).
  - Ver el estado del Bluetooth y de la conexión.
  - Listar los dispositivos **vinculados** del teléfono.
  - **Conectar** a una impresora seleccionada (la conexión queda activa
    durante toda la sesión de la app).
  - **Imprimir un ticket de prueba**.
  - Desconectar.
- Compatible con impresoras térmicas Bluetooth tipo POS de **58 mm**
  (MTP-58, GOOJPRT, Xprinter, etc.) que es lo más usado en República
  Dominicana.
- Comandos ESC/POS construidos con `esc_pos_utils`.
- Para imprimir el **detalle completo del préstamo** (cliente + datos +
  cronograma + resumen financiero + firmas), hay un botón 🖨️ en el AppBar
  de la pantalla de detalle del préstamo.

## 3. Marca del creador del sistema
Se añade la firma fija (no editable por el usuario):

> **J.F.B SYSTEM - 809-798-3301**

en los siguientes puntos:
- `lib/main.dart` como constantes:
  ```dart
  static const String creadorSistema  = 'J.F.B SYSTEM';
  static const String creadorTelefono = '809-798-3301';
  static String get   creadorFirma    => 'J.F.B SYSTEM - 809-798-3301';
  ```
- **Splash screen** (pantalla de arranque): chip dorado al pie.
- **Home screen**: chip "Powered by J.F.B SYSTEM - 809-798-3301".
- **Pantalla de configuración**: tarjeta destacada con la firma del creador.
- **Pantalla de detalle del préstamo**: pie con la firma.
- **Pantalla de impresora**: pie con la firma.
- **Todos los recibos impresos** (ticket térmico + PDF + texto).
- **Detalle del préstamo impreso** (ticket térmico + PDF + texto compartido
  por WhatsApp).

## 4. Cambios técnicos

### Nuevas dependencias en `pubspec.yaml`
```yaml
print_bluetooth_thermal: ^1.1.0   # Comunicación con impresora BT
esc_pos_utils:           ^1.1.0   # Construcción de comandos ESC/POS
permission_handler:      ^11.3.1  # Permisos Bluetooth en Android 12+
pdf:                     ^3.10.8  # Generación de PDF
printing:                ^5.12.0  # Vista previa + impresión PDF
```

### Permisos añadidos en `AndroidManifest.xml`
```xml
<uses-permission android:name="android.permission.BLUETOOTH"
    android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN"
    android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH_SCAN"
    android:usesPermissionFlags="neverForLocation"
    tools:targetApi="s" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"
    android:maxSdkVersion="30" />
```

### Archivos nuevos
- `lib/utils/bluetooth_printer_service.dart` — singleton para manejar la
  conexión con la impresora (permisos, escaneo, conectar, enviar bytes).
- `lib/utils/recibo_builder.dart` — construye los bytes ESC/POS de:
  - `construirReciboPago(...)`
  - `construirDetallePrestamo(...)`
- `lib/utils/recibo_pdf.dart` — genera PDFs equivalentes (ancho 58 mm) y
  versiones en texto plano.
- `lib/screens/impresora_screen.dart` — UI de configuración de la impresora.

### Archivos modificados
- `lib/main.dart` — constantes del creador del sistema.
- `lib/screens/splash_screen.dart` — pie con firma del creador.
- `lib/screens/home_screen.dart` — tarjeta "Impresora" + pie con firma.
- `lib/screens/configuracion_screen.dart` — entrada "Impresora Bluetooth" +
  tarjeta del creador.
- `lib/screens/prestamo_detalle.dart` — registro de pago ahora devuelve un
  recibo con menú de acciones (imprimir / WhatsApp / PDF / vista previa).
  Botón de impresión también en el AppBar para el detalle completo.
- `android/app/src/main/AndroidManifest.xml` — permisos Bluetooth.

## 5. Cómo compilar

```bash
# Desde la raíz del proyecto
flutter pub get
flutter build apk --release
# o para probar:
flutter run
```

> Requiere Flutter ≥ 3.10 / Dart ≥ 3.0.

## 6. Cómo usar la impresora Bluetooth (paso a paso)

1. Enciende tu **impresora térmica Bluetooth** (58 mm recomendado).
2. En el teléfono Android, ve a **Ajustes → Bluetooth** y **empareja** la
   impresora una sola vez (PIN típico `0000` o `1234`).
3. Abre Andry Prestamos → toca la tarjeta **"Impresora"** (o
   Configuración → Impresora Bluetooth).
4. Acepta los permisos de Bluetooth si te los pide.
5. Verás la impresora en la lista de "Dispositivos vinculados" → toca
   **Conectar**.
6. Toca **Imprimir prueba** para validar.
7. ¡Listo! Desde ahora, al registrar cualquier pago verás un menú con la
   opción de **imprimir el recibo directamente**.

---

**Sistema desarrollado por J.F.B SYSTEM · Tel. 809-798-3301**
