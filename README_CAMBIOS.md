# Andry Prestamos · v2.0 — Resumen de cambios

Esta versión introduce tres grandes mejoras solicitadas:

## 1. Aplicación de **un único prestamista por teléfono**
- Se elimina por completo la pantalla de "Prestamistas" y la posibilidad de
  registrar varios.
- Al **primer arranque** la app muestra una pantalla de **onboarding**
  (`onboarding_screen.dart`) que pide los datos del prestamista dueño del
  teléfono. Esa información se guarda **una sola vez**.
- En arranques posteriores, el `SplashScreen` detecta automáticamente si ya
  existe un prestamista configurado y entra directo al `HomeScreen`.
- En lugar de la lista de prestamistas, ahora hay una pantalla **Mi Perfil**
  (`mi_perfil_screen.dart`) donde el usuario puede ver y editar sus propios
  datos.
- El formulario de cliente (`cliente_form.dart`) ya **no muestra dropdown**
  para elegir prestamista: el cliente se asigna automáticamente al único
  prestamista de la app.
- La tabla `prestamistas` se mantiene en la base de datos por compatibilidad
  con instalaciones anteriores, pero la lógica garantiza que solo exista una
  fila (`getPrestamistaUnico()`).

## 2. **Dashboard rediseñado con préstamos por cliente**
- El nuevo `dashboard_screen.dart` ahora agrupa la información **por cliente**
  y no solo muestra totales globales.
- Cada cliente aparece como una tarjeta visualmente diferenciada con:
  - **Insignia de estado**: EN MORA (rojo), VENCE HOY (naranja), AL DÍA
    (verde) o COMPLETADO (gris).
  - **Mini-estadísticas** del cliente: número de préstamos, cuotas pendientes,
    cuotas en mora.
  - **Saldo pendiente**, **mora vigente** y **TOTAL A COBRAR** calculados al
    instante.
  - **Recordatorio de próxima cuota** con días para vencer (o días de
    retraso), monto y penalidad acumulada.
- **Banner de alertas** arriba del dashboard cuando hay cuotas vencidas hoy o
  en mora, con resumen del monto.
- **Chips de filtro**: Todos / En mora / Vencen hoy / Al día.
- Las tarjetas están ordenadas para que los clientes en mora siempre aparezcan
  primero, seguidos por los más urgentes.
- Tocando "Ver detalle" se navega directamente al préstamo más relevante del
  cliente.

Además se añade en `prestamo_detalle.dart` un botón **WhatsApp**: envía un
mensaje pre-formateado al cliente recordando su próxima cuota (o la cuota en
mora con monto + penalidad).

## 3. **Penalidad como rédito diario prorrateado**
Antes la penalidad solo sumaba cuando se completaba un período entero
(`semana_completa * monto` o `mes_completo * monto`).

Ahora **cada día vencido acumula la fracción correspondiente** del monto:

| Modalidad | Penalidad acumulada |
|-----------|-------------------|
| Diario    | `monto * días_vencidos` |
| Semanal   | `(monto / 7)  * días_vencidos` |
| Mensual   | `(monto / 30) * días_vencidos` |

Si el cliente paga antes de completar la semana o el mes, **solo se le cobra
la fracción** correspondiente a los días transcurridos desde el vencimiento.
Esto es lo que se llama "rédito diario".

- Lógica nueva: `lib/utils/calculadora_penalidad.dart`.
- Se añade la función auxiliar `penalidadPorDia(modalidad, monto)` y
  `diasParaVencer(cuota)`.
- El formulario de préstamo (`prestamo_form.dart`) muestra un texto de ayuda
  dinámico que explica la penalidad/día según la modalidad elegida.
- El diálogo de registro de pago en `prestamo_detalle.dart` muestra los
  **días de retraso** y la penalidad/día aplicada, de forma transparente.

---

## Estructura de archivos
```
lib/
├── main.dart                          # tema general + colores
├── database/db_helper.dart            # SQLite + getPrestamistaUnico()
├── models/                            # (sin cambios)
│   ├── cliente.dart
│   ├── cuota.dart
│   ├── pago.dart
│   ├── prestamista.dart
│   └── prestamo.dart
├── utils/
│   ├── calculadora_penalidad.dart     # NUEVO: rédito diario prorrateado
│   ├── formato.dart
│   └── generador_cuotas.dart
└── screens/
    ├── splash_screen.dart             # decide onboarding vs home
    ├── onboarding_screen.dart         # NUEVO: registro único
    ├── home_screen.dart               # rediseñado (sin "Prestamistas")
    ├── mi_perfil_screen.dart          # NUEVO: reemplaza prestamistas
    ├── dashboard_screen.dart          # rediseñado por cliente
    ├── clientes_screen.dart           # con popup-menu y llamada directa
    ├── cliente_form.dart              # sin dropdown de prestamista
    ├── prestamos_screen.dart          # con barra de progreso + mora viva
    ├── prestamo_form.dart             # helper dinámico penalidad/día
    ├── prestamo_detalle.dart          # botón WhatsApp + UI mejorada
    └── configuracion_screen.dart      # acceso a Mi Perfil
```

## Cómo compilar (Flutter)
```bash
# desde la raíz del proyecto descomprimido
flutter pub get
flutter build apk --release
# o
flutter run
```

Requiere Flutter ≥ 3.10 y Dart ≥ 3.0. El `pubspec.yaml` ya está actualizado
con las dependencias mínimas (`sqflite`, `path_provider`, `path`, `intl`,
`share_plus`, `url_launcher`).

## Migración de datos
La base de datos pasa de **versión 1 → 2**, pero las tablas son idénticas. No
se pierde ningún dato. Si ya tenías varios prestamistas registrados, la app
mostrará el primero como "el único" y permitirá editarlo desde "Mi Perfil".
Para limpiar manualmente puedes exportar el backup desde Configuración.
