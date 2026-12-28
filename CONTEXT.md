# Proyecto: Finanzas Personales (Flutter)

## Stack
- Flutter + Material 3
- Drift (SQLite) para persistencia
- Riverpod para state
- `cryptography` (AES-GCM, PBKDF2, base32 Crockford) para cifrado
- intl (locale es_VE)
- fl_chart (pendiente de usar en 4D)

## Reglas del proyecto
- Textos visibles al usuario: español
- Errores al usuario: vía `ProfileException(userMessage)`
- No modificar crypto_service, profile_session ni profile_controller sin pedir permiso
- Estilo: ConsumerWidget / ConsumerStatefulWidget (Riverpod)
- Diálogos con showDialog / showModalBottomSheet, no Navigator.push
- Correr `flutter test` al terminar cada tarea

## Estado actual: fases 4A y 4B completas

### Estructura de archivos