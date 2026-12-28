# Reporte de actualización de dependencias — Arca

Fecha: 2026-12-27

## Cambios aplicados

| Dependencia | Acción | Estado |
|---|---|---|
| `cupertino_icons` | Eliminada de `pubspec.yaml` (0 imports en `lib/` y `test/`). | Completado (`CupertinoIcons.ttf` ya no se empaqueta: ahorro de ~113.2 KB comprimidos / 251.6 KB raw). |
| `web_socket_channel` | Eliminada de dependencias directas en `pubspec.yaml` (0 imports en `lib/` y `test/`). | Completado (queda solo como dependencia transitiva). |
| `network_info_plus` | **Eliminada de `pubspec.yaml`** y reemplazada por el fallback en Dart puro (`NetworkInterface.list` en `lib/features/finances/state/sync_controller.dart`). | **Completado** (warning KGP eliminado para `network_info_plus`). |
| `share_plus` | Se mantiene en `^10.0.0`. | **Decisión consciente** (warning KGP aceptado temporalmente; migración coordinada en v1.0.1 post-submission). |

## Razón para mantener `share_plus` en `^10.0.0`

- `share_plus >=13.1.0` requiere `win32 ^6.0.1`, incompatible con `flutter_secure_storage ^9.2.2` (`flutter_secure_storage_windows ^3.1.2` → `win32 ^5.0.0`).
- El intento intermedio `share_plus ^12.0.2` falla compilando Android (`:share_plus:compileDebugKotlin`: `Unresolved reference 'SharePlusPendingIntent'`) y además sigue emitiendo el warning de KGP.
- No se actualiza `flutter_secure_storage` antes de la submission a F-Droid para evitar riesgo de regresión en autenticación biométrica y almacenamiento seguro de claves.

## Próximos pasos (v1.0.1 post-submission)

- Planificar migración coordinada de `flutter_secure_storage` (`^11.x`), `flutter_local_notifications` (`^23.x`) y `share_plus` (`^13.3.1`), con pruebas de biometría y exportación en dispositivo real.

## Verificación

- `network_info_plus` no aparece en `pubspec.yaml`, `lib/` ni `test/`.
- `detectLocalLanIp()` funciona solo con `dart:io` (`NetworkInterface.list`), cubierto por test en `test/sync_controller_test.dart`.
- El build Android ya solo reporta **1 warning KGP** (`share_plus`), no 2.
- `flutter analyze`: limpio.
- `flutter test`: verificado en la sesión.
