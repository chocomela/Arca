# Reporte de tamaño APK release — Arca

Fecha: 2026-12-27

## Resumen antes vs. después

| Artefacto | Antes (bytes) | Antes (MB) | Después (bytes) | Después (MB) | Reducción |
|---|---:|---:|---:|---:|---:|
| APK universal (`app-release.apk`, 3 ABIs) | 85,067,848 | 81.13 MB | — | — | — |
| APK `arm64-v8a` (`--split-per-abi`) | 28.9 MB* | 28.9 MB* | 30,099,423 | **28.71 MB** | **-64.6%** vs universal |
| APK `armeabi-v7a` (`--split-per-abi`) | — | — | 28,000,851 | **26.70 MB** | **-67.1%** vs universal |
| APK `x86_64` (`--split-per-abi`) | — | — | 31,967,191 | **30.49 MB** | **-62.4%** vs universal |

\* Medido con `flutter build apk --release --analyze-size --target-platform=android-arm64` antes de editar Gradle.

Cada APK generado con `--split-per-abi` pesa entre **32.9% y 37.6%** del APK universal base (objetivo: `< 60%`, es decir `< 48.68 MB`).

## Fase 0 — Desglose del APK universal base (81.13 MB)

Fuente: [apk-universal.txt](file:///c:/Users/abrah/Desktop/finanzas/arca/docs/size/apk-universal.txt) y [apk-arm64.txt](file:///c:/Users/abrah/Desktop/finanzas/arca/docs/size/apk-arm64.txt).

### Total nativo (`lib/`) por ABI

| ABI | Tamaño comprimido |
|---|---:|
| `arm64-v8a` | 26.33 MB (27,612,096 B) |
| `armeabi-v7a` | 24.32 MB (25,505,960 B) |
| `x86_64` | 28.07 MB (29,433,568 B) |

### Top contributors (tamaño comprimido dentro del APK)

| Entrada | Comprimido | Sin comprimir |
|---|---:|---:|
| `lib/armeabi-v7a/libapp.so` | 12.88 MB | 12.88 MB |
| `lib/x86_64/libflutter.so` | 12.47 MB | 12.47 MB |
| `lib/x86_64/libapp.so` | 12.06 MB | 12.06 MB |
| `lib/arm64-v8a/libapp.so` | 11.69 MB | 11.69 MB |
| `lib/arm64-v8a/libflutter.so` | 11.22 MB | 11.22 MB |
| `lib/armeabi-v7a/libflutter.so` | 8.23 MB | 8.23 MB |
| `lib/x86_64/libfzx.so` (`flutter_zxing`) | 1.74 MB | 1.74 MB |
| `lib/arm64-v8a/libsqlite3.so` | 1.65 MB | 1.65 MB |
| `lib/armeabi-v7a/libsqlite3.so` | 1.63 MB | 1.63 MB |
| `lib/x86_64/libsqlite3.so` | 1.63 MB | 1.63 MB |
| `lib/arm64-v8a/libfzx.so` (`flutter_zxing`) | 1.61 MB | 1.61 MB |
| `lib/armeabi-v7a/libfzx.so` (`flutter_zxing`) | 1.48 MB | 1.48 MB |
| `classes.dex` | 1.32 MB | 2.84 MB |
| `resources.arsc` | 0.28 MB | 0.28 MB |

### Verificación de `flutter_zxing` (`libfzx.so`)

| ABI | `libfzx.so` |
|---|---:|
| `arm64-v8a` | 1,644.2 KB (1.61 MB) |
| `armeabi-v7a` | 1,513.8 KB (1.48 MB) |
| `x86_64` | 1,778.9 KB (1.74 MB) |

**Conclusión Fase 4:** aunque el APK universal supera los 40 MB (81.13 MB), `flutter_zxing` **no** es el principal culpable: representa solo ~1.5–1.7 MB por ABI (4.82 MB en total). El peso del universal se debe a empaquetar las 3 ABIs completas (`libflutter.so` + `libapp.so` + `libsqlite3.so` + `libfzx.so`). Con `--split-per-abi` no hace falta excluir `x86_64`.

### Verificación de símbolos en `libapp.so`

Verificado con `llvm-readelf.exe -S` sobre `lib/arm64-v8a/libapp.so`: solo contiene `.dynstr`, `.dynsym` y `.shstrtab`. No hay `.symtab` ni secciones `.debug_*`; los símbolos de depuración ya están excluidos en release.

### Assets y fuentes

No existe carpeta `assets/` en el proyecto. Contenido de `assets/flutter_assets/` en el APK:

| Asset | Comprimido | Sin comprimir | Notas |
|---|---:|---:|---|
| `NOTICES.Z` | 113.5 KB | 115.5 KB | Generado por Flutter |
| `packages/cupertino_icons/assets/CupertinoIcons.ttf` | 113.2 KB | 251.6 KB | **Sin uso** (`cupertino_icons` no se importa en `lib/` ni `test/`) |
| `fonts/MaterialIcons-Regular.otf` | 11.9 KB | 19.7 KB | Ya tree-shaken desde 1,645,184 B (**-98.8%**) |
| `shaders/ink_sparkle.frag` | 5.2 KB | 21.3 KB | Shader Material 3 |
| `shaders/stretch_effect.frag` | 3.4 KB | 17.2 KB | Shader Material 3 |

## Optimizaciones aplicadas

1. **`--split-per-abi` documentado para release y F-Droid**
   - Actualizado `README.md` con instrucciones para compilar por ABI y universal.
   - Actualizado `docs/FDROID_NOTES.md` con el bloque `Builds` usando `--split-per-abi` y `output: build/app/outputs/flutter-apk/*.apk`.
   - Nota: `docs/FDROID_SUBMISSION.md` no existe aún en el repositorio; la configuración quedó documentada en `docs/FDROID_NOTES.md`.
2. **R8 / shrinkResources explícitos y `proguard-rules.pro`**
   - Activados `isMinifyEnabled = true`, `isShrinkResources = true` y `proguardFiles(...)` en `android/app/build.gradle.kts`.
   - Creado `android/app/proguard-rules.pro` con las reglas mínimas solicitadas (`io.sqlc.**`, `com.cryptography.**`, `androidx.biometric.**`, `com.google.android.**`).
   - Observación medida: Flutter ya aplicaba R8 por defecto en release; tras añadir `-keep class com.google.android.** { *; }`, `classes.dex` subió ligeramente de 1,353.1 KB a 1,415.4 KB comprimidos (+62.3 KB) y `resources.arsc` de 291.3 KB a 350.6 KB (+59.3 KB).

## Optimizaciones rechazadas

- **`--obfuscate` + `--split-debug-info`**: rechazado por reproducibilidad de builds en F-Droid y código open source.
- **Excluir ABI `x86_64` vía `ndk.abiFilters`**: innecesario al usar `--split-per-abi`, que entrega APKs independientes sin romper compatibilidad con emuladores `x86_64`.
- **Reemplazar `flutter_zxing`**: necesario para F-Droid sin GMS y pesa solo ~1.6 MB por ABI.
- **Eliminar `excel` / `qr_flutter` / `network_info_plus` sin aprobación**: no se removió ninguna dependencia de `pubspec.yaml` en esta sesión.

## Fase 2 — Auditoría de dependencias (`pubspec.yaml`)

| Dependencia | Imports en `lib/` | Imports en `test/` | Estado | Notas |
|---|---:|---:|---|---|
| `cupertino_icons` | 0 | 0 | **REMOVE** | Incluye `CupertinoIcons.ttf` (113.2 KB comprimidos / 251.6 KB raw) sin usarse. |
| `web_socket_channel` | 0 | 0 | **REMOVE** | No se importa en `lib/` ni `test/`. |
| `network_info_plus` | 1 | 0 | **EVALUATE** | `detectLocalLanIp()` en `sync_controller.dart` ya tiene fallback en Dart puro con `NetworkInterface.list(...)`; además dispara warning de KGP. |
| `qr_flutter` | 1 | 0 | **EVALUATE** | Solo en `lan_receive_screen.dart`. Ahorro estimado ~200 KB si se reemplaza manualmente. |
| `excel` | 1 | 1 | **EVALUATE** | Feature real (exportación XLSX); `package:excel/excel.dart` pesa ~153 KB en AOT. No tocar sin aprobación. |
| `flutter_zxing` | 1 | 0 | **KEEP** | Requerido para F-Droid sin GMS (`libfzx.so`: ~1.6 MB/ABI). |
| `drift` / `sqlite3_flutter_libs` | 9 / nativo | 81 | **KEEP** | Base de datos local. |
| `flutter_riverpod` | 67 | 59 | **KEEP** | Estado. |
| `cryptography` | 2 | 0 | **KEEP** | Cifrado de perfil y blobs. |
| `local_auth` | 1 | 0 | **KEEP** | Desbloqueo biométrico. |
| `flutter_secure_storage` | 1 | 0 | **KEEP** | Almacenamiento seguro de claves. |
| `fl_chart` | 4 | 0 | **KEEP** | Gráficas (~127 KB AOT). |
| `intl` / `flutter_localizations` | 25 / 1 | 17 | **KEEP** | i18n es/en. |
| `share_plus` / `file_picker` | 3 / 1 | 0 | **KEEP** | Exportar/importar archivos. |
| `flutter_local_notifications` / `timezone` | 1 / 2 | 0 | **KEEP** | Recordatorios locales. |
| `shared_preferences` / `path_provider` / `path` | 3 / 2 / 1 | 2 | **KEEP** | Preferencias y rutas. |
| `http` / `uuid` / `csv` | 1 / 5 / 1 | 4 / 0 / 1 | **KEEP** | Tasas BCV, IDs, exportación CSV. |

## Verificación

- `flutter analyze`: limpio (`No issues found!`).
- `flutter test`: **246/246 tests verdes**.
- `flutter build apk --release --split-per-abi`: éxito (3 APKs generados).
- Instalación y smoke test en dispositivo real / emulador: **pendiente** (no verificado en esta sesión sin dispositivo conectado).

## Backlog recomendado

1. **Eliminar `cupertino_icons` y `web_socket_channel`** de `pubspec.yaml` (ahorro inmediato de ~113 KB comprimidos en assets y menos dependencias).
2. **Afinar `proguard-rules.pro`**: retirar o acotar `-keep class com.google.android.** { *; }` (probando en dispositivo real) para recuperar los ~62 KB de `classes.dex` añadidos por esa regla amplia.
3. **Evaluar quitar `network_info_plus`**: aprovechar el fallback `NetworkInterface.list(...)` existente en `detectLocalLanIp()` y eliminar de paso el warning de Kotlin Gradle Plugin (KGP).
4. **Crear `docs/FDROID_SUBMISSION.md`** si se requiere un archivo separado de `docs/FDROID_NOTES.md`.
5. **Ejecutar smoke test en dispositivo real** (crear transacción, gráfica, sync LAN, exportación backup, escaneo QR y biometría) sobre el APK `arm64-v8a` compilado con R8.
