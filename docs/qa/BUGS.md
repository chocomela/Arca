# BUGS — Auditoría estática (Arca)

> Auditoría estática de `lib/`. No se ejecutó la app. Referencias `archivo:línea`.
> El esquema real de `app_database.dart` es **v14** (no v12 como indica el
> contexto): la versión del prompt quedó desactualizada.

## TOC
- [Resumen](#resumen)
- [🔴 Crítico](#-crítico)
- [🟡 Medio](#-medio)
- [🟢 Bajo](#-bajo)

## Resumen

| # | Título | Sev | Archivo | Esfuerzo (líneas) |
|---|--------|-----|---------|-------------------|
| B1 | Concurrencia en stock (venta/ajuste): validación no atómica | 🟡 | finances_repository.dart | ~40 |
| B2 | Líneas de venta/compra sin soft-delete ni uuid → borrado no reversible en sync | 🟡 | app_database.dart | ~60 |
| B3 | Notificaciones del perfil anterior no se cancelan al cambiar de perfil | 🟡 | notification_service.dart | ~15 |
| B4 | Venta/compra no pagada cuenta igual como ingreso/egreso (isPaid no afecta el flujo) | 🟡 | finances_repository.dart | diseño |
| B5 | `reconcileBank` no transaccional y pliega el ajuste sin registro auditable | 🟡 | finances_repository.dart | ~15 |
| B6 | CSV import no idempotente (duplica al reimportar) | 🟡 | finances_repository.dart | ~30 |
| B7 | Tasa de cambio ausente = 1.0 (fallback silencioso) | 🟢 | exchange_rate_service.dart | ~5 |
| B8 | `unlockWithBiometric` ignora lockout y estado del perfil | 🟢 | profile_controller.dart | ~5 |
| B9 | Presupuesto "hormiga" comparado por moneda con un único budget global | 🟢 | app_database.dart | ~15 |
| B10 | Auto-categorías "Ventas"/"Costo de ventas" resueltas por nombre descifrado (frágil + N descifrados) | 🟢 | finances_repository.dart | ~20 |
| B11 | Blob corrupto aborta la carga completa de una lista (sin skip por fila) | 🟢 | finances_repository.dart | ~10 |
| B12 | `currency_controller` accede a `databaseProvider` directo (salto de capa) | 🟢 | currency_controller.dart | ~10 |

---

## 🔴 Crítico

*No se detectaron bugs críticos que corrompan datos de forma determinista en el
flujo de un único usuario. Los riesgos de integridad más altos son los de
concurrencia (B1) y el borrado no replicable de líneas (B2), catalogados como
medios porque requieren condiciones específicas.*

---

## 🟡 Medio

### B1 — Concurrencia en stock: validación no atómica
**Archivo:** `lib/features/finances/data/finances_repository.dart`
**Ubicación:** `createSale` 4412–4427, `addMovement` 3845–3853
**Reproducción:** dos dispositivos/operaciones crean una venta del mismo producto
casi simultáneamente (sync LAN concurrente o doble tap rápido).
**Comportamiento actual:** el stock se valida en Dart (`_stocksByProduct` /
`_stockForProduct`) leyendo la suma de movimientos y comparando. No hay CHECK ni
bloqueo de escritura temprano; dos transacciones pueden leer el mismo stock y
ambas aprobar antes de insertar sus salidas.
**Esperado:** el stock nunca puede quedar negativo.
**Fix sugerido:** revalidar el stock dentro de la misma transacción ya con bloqueo
de escritura (`BEGIN IMMEDIATE`) o mover la validación a un trigger SQL:
`BEFORE INSERT ON inventory_movements ... WHEN NEW.type='out' AND (SELECT ...) > stock THEN RAISE(ABORT,...)`.
**Severidad:** 🟡 medio

### B2 — SaleLines / PurchaseLines sin `uuid` ni `deletedAt`
**Archivo:** `lib/core/database/app_database.dart`
**Ubicación:** `SaleLines` 323–332, `PurchaseLines` 396–405; borrado en
`deleteSale` 4606–4608 y `deletePurchase` 5405–5407
**Reproducción:** crear venta → exportar → borrar venta → sincronizar a otro
dispositivo.
**Comportamiento actual:** al borrar una venta se hace `delete` físico de las
líneas. En el archivo `.finanzas` las líneas se serializan por `saleUuid`, pero
sin `uuid`/`deletedAt` el borrado no se puede replicar como soft-delete (LWW):
el receptor que ya tenía la venta nunca recibe "estas líneas se borraron".
**Esperado:** borrado idempotente y replicable.
**Fix sugerido:** agregar `uuid` + `deletedAt` a `SaleLines`/`PurchaseLines` y
usar soft-delete; o exportar un `deletedAt` en la cabecera y regenerar líneas.
**Severidad:** 🟡 medio

### B3 — Notificaciones de perfil anterior no se cancelan
**Archivo:** `lib/core/notifications/notification_service.dart`
**Ubicación:** `syncActiveProfile` 267–274, `cancelProfileNotifications` 343–360;
llamado solo desde `root_shell.dart` 34 y `setNotificationsEnabled` 241
**Reproducción:** desbloquear perfil A (con gastos fijos programados) → bloquear →
desbloquear perfil B.
**Comportamiento actual:** `syncActiveProfile(B)` agenda B pero no cancela los
recordatorios de A; las notificaciones de A siguen programadas.
**Esperado:** al cambiar de perfil se cancelan los recordatorios de perfiles que
ya no están activos.
**Fix sugerido:** guardar el set de `profileId` trackeados y cancelar todos salvo
el activo, o llamar `cancelProfileNotifications` en `ProfileController.lock()`.
**Severidad:** 🟡 medio

### B4 — `isPaid` no afecta el movimiento de caja
**Archivo:** `lib/features/finances/data/finances_repository.dart`
**Ubicación:** `createSale` 4537–4565 / `createPurchase` 5337–5365 (siempre crea
la transacción); `markSalePaid` 4642+ / `markPurchasePaid` 5441+ (solo actualiza
la cabecera)
**Reproducción:** registrar venta con `isPaid=false` → ver resumen de ingresos.
**Comportamiento actual:** la transacción de ingreso/egreso se crea siempre, con
importe completo, sin importar `isPaid`. Marcar "pendiente de cobro/pago" no
mueve la caja ni revierte el movimiento; solo cambia un badge.
**Esperado:** o bien la venta impaga no genera movimiento hasta marcarla pagada, o
el flag se documenta como informativo y el movimiento se liga al cobro.
**Fix sugerido:** decidir el contrato (crédito vs caja) y, si corresponde, crear/
eliminar la transacción en `markSalePaid`/`markSaleUnpaid` (o vincular `paidDate`).
**Severidad:** 🟡 medio (de diseño; riesgo de doble conteo si el usuario compensa
manualmente)

### B5 — `reconcileBank` sin transacción y sin traza del ajuste
**Archivo:** `lib/features/finances/data/finances_repository.dart`
**Ubicación:** 456–521
**Reproducción:** dos reconciliaciones rápidas o una reconciliación mientras se
registra un movimiento.
**Comportamiento actual:** lee balance (`balancesByBank`), calcula `adjustment`,
actualiza `initialBalanceCents`. No está envuelto en `db.transaction`; no se crea
movimiento de ajuste ni registro de la diferencia.
**Esperado:** operación atómica y auditable.
**Fix sugerido:** envolver en `db.transaction` y, opcionalmente, persistir un
`InventoryMovements`/`Transactions` de ajuste (referencia `referenceType='adjust'`)
o un campo `lastReconciliationAdjustmentCents`.
**Severidad:** 🟡 medio

### B6 — CSV import no idempotente
**Archivo:** `lib/features/finances/data/finances_repository.dart`
**Ubicación:** `importTransactionsFromCsv` 7318–7327 (comentario 7316–7317 lo
documenta)
**Reproducción:** importar el mismo CSV dos veces en la misma cuenta.
**Comportamiento actual:** cada fila genera una transacción nueva con UUID nuevo;
no hay dedup por (fecha, importe, descripción, cuenta).
**Esperado:** opción de omitir duplicados o confirmación explícita.
**Fix sugerido:** detectar duplicados por hash de la fila normalizada antes de
insertar (aditivo, no destructivo).
**Severidad:** 🟡 medio

---

## 🟢 Bajo

### B7 — Tasa ausente = 1.0 en silencio
**Archivo:** `lib/core/currency/exchange_rate_service.dart`
**Ubicación:** 46 `return row?.rateToBase ?? 1.0;`
**Reproducción:** perfiles con varias monedas sin tasa cacheada (sin red).
**Comportamiento actual:** un equivalente se calcula con tasa 1.0 (VES = USD) sin
advertir, mostrando un equivalente incorrecto.
**Esperado:** fallback explícito o marcado "sin tasa".
**Fix sugerido:** devolver `null`/lanzar y pintar "—" o "sin tasa" en UI.
**Severidad:** 🟢 bajo

### B8 — Biometría ignora lockout y estado
**Archivo:** `lib/features/profiles/profile_controller.dart`
**Ubicación:** `unlockWithBiometric` 460–506
**Reproducción:** perfil bloqueado por PIN (3 fallos) → usar huella.
**Comportamiento actual:** `unlockWithBiometric` no consulta `isLockedOut` ni
`profile.isActive`; desbloquea y además marca el perfil activo.
**Esperado:** decisión explícita: o respeta lockout o lo documenta (hoy está
documentado como bypass) y valida que el perfil esté activo.
**Fix sugerido:** `if (isLockedOut(profileId)) throw ProfileException(...)` (si se
decide cerrar el bypass).
**Severidad:** 🟢 bajo

### B9 — Budget "hormiga" único comparado por moneda
**Archivo:** `lib/core/database/app_database.dart`
**Ubicación:** `antProgressByCurrency` 2305–2315
**Reproducción:** gastos hormiga en USD y VES con `monthlyAntBudgetCents` seteado.
**Comportamiento actual:** el mismo `budgetCents` se asigna a cada fila de moneda
y `_computeBudgetProgress` compara por separado; el agregado no normaliza.
**Esperado:** presupuesto por moneda o comparación sobre un total normalizado a la
moneda preferida.
**Fix sugerido:** normalizar `spentCents` a la moneda preferida antes de comparar,
o permitir presupuesto por moneda.
**Severidad:** 🟢 bajo

### B10 — Auto-categorías resueltas por nombre descifrado
**Archivo:** `lib/features/finances/data/finances_repository.dart`
**Ubicación:** `createSale` 4503–4535, `createPurchase` 5300–5335
**Reproducción:** usuario renombra o duplica la categoría "Ventas"/"Costo de
ventas".
**Comportamiento actual:** busca la categoría descifrando todas las de la
dirección y comparando `name.trim()`; frágil (nombre cambiado → crea otra) y hace
N descifrados por operación.
**Esperado:** categoría de sistema identificada de forma estable (flag/código), no
por nombre.
**Fix sugerido:** columna `isSystem` o `systemKey` en `categories`, resuelta en
una sola consulta.
**Severidad:** 🟢 bajo

### B11 — Blob corrupto aborta la lista completa
**Archivo:** `lib/features/finances/data/finances_repository.dart`
**Ubicación:** `_guarded` 61–70 (mapea `SecretBoxAuthenticationError` a
`ProfileException`); loops de descifrado en listados (p. ej. `listDebtPayments`
7154–7166)
**Reproducción:** una fila con `encrypted_name` corrupto.
**Comportamiento actual:** el descifrado lanza y la pantalla completa falla; no
hay skip por fila ni marca de corrupción.
**Esperado:** degradación parcial (mostrar fila "no descifrable") y reporte.
**Fix sugerido:** try/catch por fila con placeholder localizado.
**Severidad:** 🟢 bajo

### B12 — `currency_controller` salta la capa de repositorio
**Archivo:** `lib/features/finances/state/currency_controller.dart`
**Ubicación:** 13 `final db = ref.watch(databaseProvider);`
**Reproducción:** N/A (arquitectura).
**Comportamiento actual:** el controller observa/lee `databaseProvider` directo
para tasas cacheadas, rompiendo la regla "controllers → repo → db".
**Esperado:** exponer tasas vía `FinancesRepository`/servicio y mantener el
controller desacoplado de Drift.
**Fix sugerido:** mover la lectura de tasas cacheadas a `ExchangeRateService` y
exponer un provider derivado.
**Severidad:** 🟢 bajo
