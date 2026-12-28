# IMPROVEMENTS — Propuestas priorizadas (sin tocar código)

> Complementa a `BUGS.md`. Aquí no se repiten los bugs; solo mejoras de
> performance, UX, accesibilidad, seguridad, testing, arquitectura y F-Droid.

## TOC
- [Resumen](#resumen)
- [Performance](#performance)
- [UX](#ux)
- [Accesibilidad](#accesibilidad)
- [Seguridad](#seguridad)
- [Testing](#testing)
- [Arquitectura](#arquitectura)
- [F-Droid](#f-droid)

## Resumen

| # | Categoría | Título | Impacto | Esfuerzo |
|---|-----------|--------|---------|----------|
| I1 | Performance | Paginación faltante en listados grandes | alto | M |
| I2 | Performance | Descifrado N+1 en listados (nombre/notas por fila) | medio | L |
| I3 | Performance | Índices faltantes: `products(sku)`, `products(barcode)`, `customers(email)` | medio | S |
| I4 | UX | Confirmación de importación CSV (no idempotente) | alto | S |
| I5 | UX | Feedback de carga en export/import y sync | medio | M |
| I6 | Accesibilidad | Semantics/labels en botones solo-icono y charts | medio | L |
| I7 | Accesibilidad | Text scaling en tarjetas con `maxLines`/elipsis | bajo | M |
| I8 | Seguridad | Token de sync en logs/estado (no persistir) | medio | S |
| I9 | Seguridad | Descifrado innecesario en comparaciones por nombre | bajo | M |
| I10 | Testing | Tests de sync LAN flaky (puertos/timeouts) | medio | M |
| I11 | Arquitectura | Extraer widget compartido de "línea de documento" (Sale/Purchase) | medio | L |
| I12 | Arquitectura | Unificar `periodKey` helper (Dart + trigger) | bajo | S |
| I13 | F-Droid | `READ_EXTERNAL_STORAGE` transitivo (image_picker) | medio | S |
| I14 | F-Droid | Anti-feature `NonFreeNet`/`Tracking` review de dependencias | bajo | S |

---

## Performance

### I1 — Paginación faltante en listados grandes
**Impacto:** alto · **Esfuerzo:** M
**Descripción:** `TransactionsScreen` pagina (`limit/offset`), pero productos,
clientes, proveedores, ventas, compras, envíos, deudas y movimientos de inventario
cargan listas completas en memoria.
**Propuesta:** adoptar el mismo patrón `limit/offset` + `hasMore` que ya usa
`listTransactions` en los controllers/estados de esas pantallas.

### I2 — Descifrado N+1 en listados
**Impacto:** medio · **Esfuerzo:** L
**Descripción:** en listados se descifra `name`/`notes`/`description` por fila con
`await session.decryptString(...)` dentro del loop (p. ej. `listDebtPayments`,
tarjetas de venta/compra, categorías).
**Propuesta:** agrupar el descifrado o cachear por `uuid` en la sesión; evaluar si
el costo real lo justifica antes de invertir (requiere medición).

### I3 — Índices faltantes
**Impacto:** medio · **Esfuerzo:** S
**Descripción:** no hay índice para búsqueda por `sku`/`barcode` (escaneo de
código) ni por `customers.email`.
**Propuesta:**
```sql
CREATE INDEX IF NOT EXISTS idx_products_sku ON products(sku) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_customers_profile_active ON customers(profile_id, is_active, deleted_at);
```

---

## UX

### I4 — Confirmación de importación CSV
**Impacto:** alto · **Esfuerzo:** S
**Descripción:** el CSV import no es idempotente (ver BUGS B6); un doble tap
duplica movimientos.
**Propuesta:** diálogo previo con el número de filas detectadas y botón claro
"Importar"; después de la primera importación mostrar el reporte `inserted`.

### I5 — Feedback de carga en export/import y sync
**Impacto:** medio · **Esfuerzo:** M
**Descripción:** export/import `.finanzas`, Excel y CSV muestran snackbar solo al
final; sync LAN depende de mensajes de estado, pero el export cifrado puede tardar
sin indicador continuo.
**Propuesta:** indicador de progreso por pasos (cifrar → serializar → compartir) o
al menos deshabilitar el botón con spinner mientras `_syncBusy`.

---

## Accesibilidad

### I6 — Semantics/labels en botones solo-icono
**Impacto:** medio · **Esfuerzo:** L
**Descripción:** múltiples `IconButton` sin `tooltip` ni `semanticLabel` en tablas
(editar/eliminar) y en controles de charts.
**Propuesta:** revisión sistemática de `IconButton`/`Icon` accionables y añadir
`tooltip`/`Semantics(label: ...)` localizados.

### I7 — Text scaling en tarjetas con elipsis
**Impacto:** bajo · **Esfuerzo:** M
**Descripción:** tarjetas con `maxLines: 1` + `TextOverflow.ellipsis` pueden
romper layout con accesibilidad de fuente grande.
**Propuesta:** pruebas con `MediaQuery(textScaler)` alto y uso de
`maxLines`/`softWrap` verificando que no se desborde.

---

## Seguridad

### I8 — Token de sync expuesto
**Impacto:** medio · **Esfuerzo:** S
**Descripción:** el token de 6 dígitos de `LanSyncServer` se muestra en pantalla
(necesario) pero hay que asegurar que no se persiste en logs ni en estado
exportable.
**Propuesta:** auditoría de `debugPrint`/`print` y de `SyncState` para confirmar
que el token no queda en disco ni en el payload `.finanzas`.

### I9 — Descifrado innecesario en comparaciones por nombre
**Impacto:** bajo · **Esfuerzo:** M
**Descripción:** `createSale`/`createPurchase` descifran todas las categorías para
encontrar "Ventas"/"Costo de ventas" (ver BUGS B10).
**Propuesta:** `systemKey`/`isSystem` en categorías (aditivo) y búsqueda directa.

---

## Testing

### I10 — Tests de sync LAN flaky
**Impacto:** medio · **Esfuerzo:** M
**Descripción:** los tests de `lan_sync_server`/`sync_controller` usan puertos y
timeouts reales; son sensibles a timing y pueden fallar de forma intermitente.
**Propuesta:** inyectar reloj/sockets y usar puertos efímeros con reintentos;
extraer el protocolo a funciones puras testeadas sin red.

---

## Arquitectura

### I11 — Extraer widget compartido "línea de documento"
**Impacto:** medio · **Esfuerzo:** L
**Descripción:** `SaleFormScreen` y `PurchaseFormScreen` duplican el formulario de
líneas (producto, cantidad, costo/precio, subtotal) y la preview de stock.
**Propuesta:** un widget `DocumentLinesEditor` parametrizado (modo sale/purchase),
sin tocar schema ni controladores.

### I12 — Unificar validación de `periodKey`
**Impacto:** bajo · **Esfuerzo:** S
**Descripción:** la validación `YYYY-MM` está duplicada en Dart
(`_validatePeriodKey`) y en el trigger SQL (`GLOB`). Riesgo de divergencia.
**Propuesta:** mantener el trigger como fuente de verdad y hacer que Dart reutilice
el mismo patrón/constante (o delegar solo en el trigger).

---

## F-Droid

### I13 — `READ_EXTERNAL_STORAGE` transitivo
**Impacto:** medio · **Esfuerzo:** S
**Descripción:** el manifiesto fusionado incluye `READ_EXTERNAL_STORAGE` aportado
transitivamente (image_picker vía flutter_zxing). No lo usamos.
**Propuesta:**
```xml
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"
    tools:node="remove" />
```

### I14 — Revisión de anti-features
**Impacto:** bajo · **Esfuerzo:** S
**Descripción:** confirmar en metadata F-Droid que no se marque `NonFreeNet`
(solo dolarapi/pydolarve para tasas, con fallback local) ni `Tracking`.
**Propuesta:** documentar que la red se usa únicamente para tasas BCV y sync LAN
local; evaluar ofrecer modo "sin red" que use solo tasas manuales/cache.
