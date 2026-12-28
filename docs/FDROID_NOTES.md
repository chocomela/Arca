# Notas para F-Droid — arca

Esta nota documenta el uso de red, privacidad, permisos y dependencias de
`arca` de cara a la publicación en F-Droid.

## Uso de red

- La única funcionalidad que usa red es la actualización de tasas de cambio
  BCV (dólar/EUR) mediante HTTPS a:
  - `https://ve.dolarapi.com/v1/dolares/oficial`
  - `https://ve.dolarapi.com/v1/euros/oficial`
  - `https://pydolarve.org/api/v1/dollar?monitor=bcv` (respaldo si falla
    DolarAPI)
- Las tasas se guardan en la base SQLite local. Si no hay red o las APIs
  fallan, la app usa la última tasa cacheada (o muestra «sin tasa» / `—` sin
  inventar equivalencias).
- Los servicios son APIs públicas y abiertas; no hay cuentas, claves de API
  ni servicios propietarios de pago.
- **Anti-feature `NonFreeNet`: NO aplica.**

## Tracking

- **Ninguno.**
- Sin analytics, sin crash reporting, sin publicidad, sin SDKs de redes
  sociales ni identificadores de seguimiento.
- El identificador de dispositivo (`device_id`) es un UUID local usado solo
  para la sincronización LAN opcional; no se envía a ningún servidor.

## Anti-features a declarar en metadata

- **Ninguna.**

## Permisos Android finales (post I13)

Verificados con `aapt dump permissions` sobre el APK debug generado tras I13:

- `android.permission.INTERNET` — consultar tasas BCV por HTTPS.
- `android.permission.ACCESS_NETWORK_STATE` — detectar conectividad.
- `android.permission.ACCESS_WIFI_STATE` — sincronización LAN/WiFi.
- `android.permission.CAMERA` — escaneo de códigos QR (sincronización LAN y
  códigos de barras de productos).
- `android.permission.POST_NOTIFICATIONS` — recordatorios locales opcionales.
- `android.permission.USE_BIOMETRIC` — desbloqueo biométrico opcional.
- `android.permission.RECEIVE_BOOT_COMPLETED` — reprogramar recordatorios
  locales tras reiniciar el dispositivo.

Permisos heredados de plugins que se mantienen por necesidad funcional:

- `android.permission.VIBRATE` — vibración de notificaciones locales
  (`flutter_local_notifications`).
- `android.permission.USE_FINGERPRINT` — compatibilidad con desbloqueo
  biométrico en versiones antiguas de Android (`local_auth`).
- `com.example.arca.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` — permiso
  interno de AndroidX con nivel de protección `signature`; no es accesible
  para otras apps.

Permisos explícitamente **retirados** del manifiesto fusionado:

- `android.permission.RECORD_AUDIO`
- `android.permission.WRITE_EXTERNAL_STORAGE`
- `android.permission.READ_EXTERNAL_STORAGE`

## Dependencias propietarias

- **Ninguna.**
- ML Kit fue retirado; el escaneo usa `flutter_zxing` (ZXing, Apache-2.0).
- El resto de dependencias son paquetes open source de pub.dev y los SDKs de
  Flutter/Android.

## Builds (split-per-abi)

Para F-Droid se recomienda compilar APKs separados por ABI (F-Droid admite múltiples APKs por versión):

```yaml
Builds:
  - versionName: 1.0.0
    versionCode: 1
    build:
      - $$flutter$$/bin/flutter build apk --release --split-per-abi
    output: build/app/outputs/flutter-apk/*.apk
```

## Licencia

- **GPL-3.0-or-later** (pendiente agregar el archivo `LICENSE` en la
  preparación de F-Droid).
