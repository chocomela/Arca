# Revisión de arquitectura de base de datos (schema v14)

> El contexto del prompt dice "schema v12", pero `app_database.dart` declara
> `schemaVersion = 14` (línea 670). Esta revisión documenta el **v14 real**.
> Solo propuestas aditivas; no se migra nada.

## TOC
- [1. Diagrama](#1-diagrama)
- [2. Inventario de tablas](#2-inventario-de-tablas)
- [3. Índices](#3-índices)
- [4. Constraints](#4-constraints)
- [5. Soft-delete](#5-soft-delete)
- [6. Denormalizaciones](#6-denormalizaciones)
- [7. Propuestas de mejora](#7-propuestas-de-mejora)
- [8. Compatibilidad i18n + multi-moneda + sync](#8-compatibilidad-i18n--multi-moneda--sync)
- [9. Riesgos](#9-riesgos)

## 1. Diagrama

Véase `ENTITY_RELATIONSHIPS.md` para el `erDiagram` completo. Resumen de capas:

| Grupo | Tablas |
|-------|--------|
| Core | Profiles, Banks, Categories, Transactions |
| Scheduled | ScheduledItems, Templates |
| Business | Products, InventoryMovements, Customers, Sales, SaleLines, Suppliers, Purchases, PurchaseLines, Shipments, ShipmentEvents |
| Extras | SavingsGoals, SavingsContributions, Debts, DebtPayments |
| Rates | ExchangeRates |
| Otros | AlertLog |

El engine usa `PRAGMA foreign_keys = ON`, `journal_mode = WAL`,
`synchronous = NORMAL`, `temp_store = MEMORY` (`beforeOpen`, 722–727). Las
validaciones de dominio se implementan con triggers en `_createIndexesAndGuards()`
y se regeneran en cada migración y si quedaron desactualizados
(`_refreshGuardsIfOutdated`).

## 2. Inventario de tablas

| Tabla | Filas estimadas | Propósito | Criticalidad |
|-------|-----------------|-----------|--------------|
| Profiles | 1–5 | Identidad + claves (PIN/recovery/biometría) | 🔴 |
| Banks | 1–20 | Cuentas y saldos | 🔴 |
| Categories | 5–200 | Árbol de categorías con presupuesto | 🟡 |
| Transactions | alta (crece) | Libro mayor | 🔴 |
| ScheduledItems | 1–100 | Programaciones (fijos/ingresos/cuotas) | 🟡 |
| Templates | 1–100 | Plantillas de movimiento | 🟢 |
| ExchangeRates | pocas | Tasas respecto al USD | 🟡 |
| Products | 1–5.000 | Catálogo + stock derivado | 🔴 |
| InventoryMovements | alta | Historial de stock | 🔴 |
| Customers | 1–1.000 | Clientes | 🟢 |
| Sales / SaleLines | media | Ventas (cabecera/líneas) | 🔴 |
| Suppliers | 1–1.000 | Proveedores | 🟢 |
| Purchases / PurchaseLines | media | Compras | 🔴 |
| Shipments / ShipmentEvents | media | Envíos + historial append-only | 🟡 |
| SavingsGoals / SavingsContributions | media | Metas y aportes | 🟡 |
| Debts / DebtPayments | media | Deudas y pagos | 🟡 |
| AlertLog | baja | Alertas ya mostradas | 🟢 |

## 3. Índices

### Existentes (verificados en `_createIndexesAndGuards`)

- Bancos: `idx_banks_profile_active(profile_id, is_active)`.
- Categorías: `(profile_id, direction)`, `(profile_id, parent_id)`.
- Plantillas: `(profile_id, usage_count DESC, id DESC)`.
- Programaciones: `(profile_id, kind, is_active)`, `bank_id`, `category_id`.
- Movimientos: `(profile_id, date DESC, id DESC)`,
  `(profile_id, direction, date DESC)`, `(profile_id, scheduled_item_id, period_key)`,
  `(profile_id, is_ant_expense, date)`, `(profile_id, bank_id, date)`,
  `(profile_id, category_id, date)`, `(profile_id, deleted_at)`,
  `(profile_id, updated_at)`.
- Únicos parciales para idempotencia de programaciones:
  `idx_tx_unique_sched_period`, `idx_tx_unique_sched_installment`.
- `uuid` únicos en todas las tablas syncables (profiles, banks, categories,
  scheduled_items, templates, transactions, products, inventory, customers,
  sales, suppliers, purchases, shipments, shipment_events, goals, contributions,
  debts, debt_payments).
- Business: `idx_products_profile`, `idx_inv_prod_date`, `idx_inv_deleted`,
  `idx_customers_profile`, `idx_sales_profile_date`, `idx_sales_deleted`,
  `idx_salelines_sale`, `idx_salelines_product`, `idx_suppliers_profile`,
  `idx_purchases_profile_date`, `idx_purchases_deleted`,
  `idx_purchaselines_purchase`, `idx_purchaselines_product`,
  `idx_shipments_profile`, `idx_shipments_status`, `idx_shipment_events_shipment`.
- Extras: `idx_goals_profile`, `idx_goals_profile_active`, `idx_contrib_goal_date`,
  `idx_contrib_goal_deleted`, `idx_debts_profile`, `idx_debts_profile_dir`,
  `idx_debt_payments_debt_date`, `idx_debt_payments_profile_deleted`.
- `idx_alert_log_profile_key(profile_id, alert_key)` único.
- `idx_rates_currency_date(currency, fetched_at DESC)`.

### Faltantes sugeridos

| Query | Índice propuesto |
|-------|------------------|
| Escaneo por `sku` / `barcode` | `products(sku)`, `products(barcode)` (parciales `WHERE deleted_at IS NULL`) |
| Búsqueda de clientes por email | `customers(profile_id, is_active)` + considerar indexar `encrypted_email` no es útil (cifrado) |
| Reporte mensual por `period_key` (sin `scheduled_item_id`) | `transactions(profile_id, period_key)` |
| Deudas por estado | ya cubierto por `idx_debts_profile_dir` |
| Sales/Purchases por `transaction_id` | `sales(transaction_id)`, `purchases(transaction_id)` (al borrar/editar tx vinculada) |

## 4. Constraints

### Foreign keys

Todas las tablas hijas referencian `Profiles` con `CASCADE`. Las referencias a
entidades "padre" de dominio usan `SET NULL` (bancos, categorías, programación,
cliente, proveedor, venta en envíos, movimiento en deudas). `SaleLines.product_id`
y `PurchaseLines.product_id` usan `RESTRICT` para no borrar un producto con
historial; `Sales.bank_id` y `Purchases.bank_id` usan `RESTRICT`.

**Huérfanas posibles (aceptadas por diseño):** `transactions.scheduled_item_id`
queda `NULL` al borrar la programación (SET NULL) y el trigger permite editar
cuotas huérfanas (app_database 1727–1742). No hay FK huérfana sin cubrir.

### NOT NULL

Los campos monetarios (`amount_cents`, `principal_cents`, `target_cents`,
`subtotal/total`, `initial_balance_cents`) y los `encrypted_*` obligatorios son
NOT NULL. Los opcionales (`notes`, `deadline`, `due_date`, `paid_date`,
`monthly_budget_cents`, `parent_id`, `category_id`, `bank_id`…) son nullable
intencionalmente.

### CHECK / enums (implementados por triggers)

| Campo | Validación | Dónde |
|-------|-----------|-------|
| `categories.direction` | `income`/`expense` | trigger |
| `categories.monthly_budget_cents >= 0` | trigger | insert/update |
| `categories.parent_id` coherente (perfil+dirección, no auto-padre) | trigger | insert/update |
| `scheduled_items.kind` | `income`/`fixed_expense`/`installment` | trigger |
| `scheduled_items.amount_cents > 0`, `interval_months >= 1`, `day_of_month 1–31`, cuotas válidas | trigger | insert/update |
| `templates.direction`, `amount_cents > 0`, `is_ant_expense ⇒ expense`, `usage_count >= 0` | trigger | insert/update |
| `transactions.direction`, `amount_cents` (≥0 solo si programación con `period_key`), `is_ant_expense ⇒ expense`, `period_key` formato, coherencia banco/categoría/programación, cuota asociada a compra | trigger | insert/update |
| `profiles.monthly_ant_budget_cents >= 0` | trigger | insert/update |

**Sin CHECK (string libre):** `products.unit`, `shipments.status`,
`debts.direction`, `inventory_movements.type/reference_type`,
`sales/purchases.is_paid`. Son candidatos a CHECK o a validación en repo.

### UNIQUE

- `uuid` único en todas las tablas syncables (índices parciales/no parciales).
- `idx_tx_unique_sched_period` y `idx_tx_unique_sched_installment` garantizan
  idempotencia de programaciones.
- **No único:** `products.sku`, `products.barcode`, `customers.email`,
  `suppliers.email`. Dos productos pueden compartir SKU/código.

## 5. Soft-delete

| Con `deletedAt` | Sin `deletedAt` |
|-----------------|-----------------|
| Banks, Categories, ScheduledItems, Templates, Transactions, Products, InventoryMovements, Customers, Sales, Suppliers, Purchases, Shipments, SavingsGoals, SavingsContributions, Debts, DebtPayments | SaleLines, PurchaseLines, ShipmentEvents, AlertLog, ExchangeRates |

- `SaleLines`/`PurchaseLines`: reemplazo físico (el borrado de la venta/compra hace
  `DELETE`). Limitación de sync (BUGS B2).
- `ShipmentEvents`: append-only por diseño (historial inmutable).
- `AlertLog`/`ExchangeRates`: no son syncables por perfil.

**Queries que no filtran `deletedAt`:** los helpers internos que leen
`inventory_movements` para stock (`_stocksByProduct`, `_stockForProduct`) filtran
`deletedAt IS NULL` implícitamente vía `get()` de filas y suma de `type`, pero
conviene verificar cada nueva consulta agregada. `balancesByBank` filtra
`transactions.deletedAt IS NULL` (join 2543–2544). `antProgressByCurrency`,
`expenseByCategory`, `pendingPeriodItems`, `pendingInstallments` filtran. La
regla general está respetada; el riesgo es una consulta futura que olvide el
filtro.

## 6. Denormalizaciones

1. **`line_total_cents` = `quantity * unit_price/cost_cents`.** Se congela al
   guardar. Es intencional (el total histórico no cambia si luego se edita el
   precio); el riesgo es drift si se edita una línea sin recalcular. No hay
   trigger que asegure `line_total = qty * unit`, se confía en el repo.

2. **`Sales.total_cents` / `Purchases.total_cents` = subtotal + tax.** Idem, se
   congela; el repo los calcula.

3. **Duplicación entre `Sales` y `Transactions`.** Cada venta crea una
   transacción con el mismo importe (y `Sales.transaction_id` apunta a ella). Es
   la fuente de verdad del flujo, pero implica que borrar/editar la venta debe
   mantener ambos en sincronía (lo hace `deleteSale`). Riesgo de drift si se edita
   el total de una venta sin actualizar la transacción (hoy no hay `updateSale`).

4. **Estados imposibles no forzados:** `is_paid=true` con `paid_date=null`
   (posible si se marca pagada sin fecha; el repo usa `paidDate ?? now`), y
   `is_paid=false` con `paid_date` no nulo. No hay CHECK.

5. **`banks.last_reconciliation_balance_cents`** guarda el último saldo real, pero
   el balance "calculado" siempre se deriva de `initial_balance + movimientos`;
   `initial_balance` se reescribe en cada reconciliación (BUGS B5).

6. **`Templates.usage_count`** es un contador derivado actualizado a mano; no hay
   fuente canónica (podría recalcularse del historial, pero se mantiene por
   simplicidad).

## 7. Propuestas de mejora

Cada propuesta con impacto, esfuerzo y riesgo de migración. SQL **no ejecutado**.

### P1 — CHECK para enums y estados
**Impacto:** medio · **Esfuerzo:** S · **Riesgo:** bajo (aditivo, valida filas nuevas)

```sql
-- Ejemplos (NO ejecutados):
CREATE TRIGGER IF NOT EXISTS trg_products_unit_validate
BEFORE INSERT ON products WHEN NEW.unit NOT IN ('unit','kg','l','box')
BEGIN SELECT RAISE(ABORT, 'unit no válida'); END;

CREATE TRIGGER IF NOT EXISTS trg_shipments_status_validate
BEFORE INSERT ON shipments
WHEN NEW.status NOT IN ('pending','picked_up','in_transit','delivered','failed','returned')
BEGIN SELECT RAISE(ABORT, 'status no válido'); END;

CREATE TRIGGER IF NOT EXISTS trg_debts_direction_validate
BEFORE INSERT ON debts WHEN NEW.direction NOT IN ('owed_to_me','i_owe')
BEGIN SELECT RAISE(ABORT, 'direction no válida'); END;
```
**Migración:** crear triggers (no requieren ALTER); validar filas existentes
antes de activar si se quiere retro-compatibilidad.

### P2 — Índices de búsqueda
**Impacto:** medio · **Esfuerzo:** S · **Riesgo:** nulo

```sql
CREATE INDEX IF NOT EXISTS idx_products_sku ON products(sku) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_sales_transaction ON sales(transaction_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_purchases_transaction ON purchases(transaction_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tx_profile_period ON transactions(profile_id, period_key);
```

### P3 — Soft-delete y `uuid` en líneas
**Impacto:** alto (sync) · **Esfuerzo:** M · **Riesgo:** medio (toca tablas hijas)

```sql
ALTER TABLE sale_lines ADD COLUMN uuid TEXT;
ALTER TABLE sale_lines ADD COLUMN deleted_at INTEGER;
ALTER TABLE purchase_lines ADD COLUMN uuid TEXT;
ALTER TABLE purchase_lines ADD COLUMN deleted_at INTEGER;
```
**Migración:** columnas nullable aditivas, backfill de `uuid` en Dart, y cambio de
`deleteSale`/`deletePurchase` a soft-delete de líneas (código, no schema).

### P4 — CHECK de coherencia pagos/fechas
**Impacto:** bajo · **Esfuerzo:** S · **Riesgo:** bajo

```sql
CREATE TRIGGER IF NOT EXISTS trg_sales_paid_date
BEFORE UPDATE OF is_paid, paid_date ON sales
WHEN NEW.is_paid = 1 AND NEW.paid_date IS NULL
BEGIN SELECT RAISE(ABORT, 'venta pagada sin fecha'); END;
```

### P5 — Columna de origen/dispositivo para sync
**Impacto:** medio · **Esfuerzo:** M · **Riesgo:** bajo (aditiva)

```sql
ALTER TABLE transactions ADD COLUMN origin_device_id TEXT;
ALTER TABLE transactions ADD COLUMN last_modified_by TEXT;
```
**Migración:** aditiva, nullable; útil para LWW con relojes desviados y auditoría.

### P6 — `system_key` en categorías
**Impacto:** bajo · **Esfuerzo:** S · **Riesgo:** bajo

```sql
ALTER TABLE categories ADD COLUMN system_key TEXT;
```
**Migración:** aditiva; evitar la resolución por nombre de "Ventas"/"Costo de
ventas" (BUGS B10).

## 8. Compatibilidad i18n + multi-moneda + sync

- **Sync multi-dispositivo:** las tablas syncables tienen `uuid` + `updatedAt` +
  `deletedAt`; el merge es LWW por `updatedAt`. `formatVersion=1`. Falta
  `origin_device_id`/`last_modified_by` (P5) y las líneas no son syncables por
  soft-delete (P3).
- **Moneda:** los importes son enteros en centavos por moneda (sin normalización
  forzada); los reportes agrupan por `currency` para no sumar monedas distintas
  (`antProgressByCurrency`, `expenseByCategory`, `projectedRemainingByCurrency`).
  La conversión usa `ExchangeRates.rate_to_base` (global, no por perfil) y
  `profiles.preferred_currency`.
- **i18n:** el schema no almacena idioma; los `encrypted_*` guardan el texto del
  usuario tal cual (sin traducción). Los errores de trigger están en español y se
  mapean en `_extractSqliteUserMessage` (limitación conocida).
- **`period_key`:** se asigna en el momento de registrar un movimiento programado
  (el período al que corresponde el pago), no la fecha de cobro; una tx de
  noviembre cobrada en diciembre conserva `period_key=2025-11` (correcto para
  reportes por período), pero `date` es la fecha real de cobro. Hay que decidir en
  UI si el reporte usa `date` o `period_key` para no mezclar criterios.

## 9. Riesgos

| # | Riesgo | Severidad |
|---|--------|-----------|
| R1 | Stock validado en Dart, no atómico (concurrencia) → stock negativo | 🟡 |
| R2 | Líneas sin soft-delete/uuid → borrado no replicable en sync | 🟡 |
| R3 | Doble fuente de verdad venta↔transacción sin `updateSale` (editar venta no sincroniza la tx) | 🟡 |
| R4 | `is_paid` no afecta el flujo de caja → reportes que no reflejan cobro/pago real | 🟡 |
| R5 | `rate_to_base ?? 1.0` → equivalentes erróneos sin aviso cuando falta tasa | 🟢 |
