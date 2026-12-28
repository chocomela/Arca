# Modelo Entidad-Relación (Arca)

> Esquema real `app_database.dart` **v14**. Se omiten `createdAt`/`updatedAt`
> genéricos salvo donde son relevantes; `deletedAt` se indica cuando existe
> (soft-delete).

## TOC
- [Diagrama Mermaid](#diagrama-mermaid)
- [Relaciones y acciones de FK](#relaciones-y-acciones-de-fk)
- [Notas de diseño](#notas-de-diseño)

## Diagrama Mermaid

```mermaid
erDiagram
    %% ============ CORE ============
    PROFILES {
        INT id PK
        TEXT name
        BLOB salt
        BLOB pin_hash
        BLOB encrypted_master_key_with_pin
        BLOB recovery_salt
        BLOB recovery_code_hash
        BLOB encrypted_master_key_with_recovery
        BLOB encrypted_recovery_code
        INT monthly_ant_budget_cents
        BOOL smart_alerts_enabled
        TEXT preferred_currency
        TEXT uuid UK
        TEXT profile_type
        TEXT business_name
        TEXT tax_id
        BOOL is_active
        DATETIME last_used_at
    }
    BANKS {
        INT id PK
        INT profile_id FK
        BLOB encrypted_name
        TEXT currency
        INT initial_balance_cents
        BOOL is_active
        DATETIME last_reconciliation_date
        INT last_reconciliation_balance_cents
        TEXT uuid UK
        DATETIME deleted_at
    }
    CATEGORIES {
        INT id PK
        INT profile_id FK
        INT parent_id FK
        BLOB encrypted_name
        TEXT direction
        INT monthly_budget_cents
        TEXT color_hex
        TEXT icon_name
        TEXT uuid UK
        DATETIME deleted_at
    }
    TRANSACTIONS {
        INT id PK
        INT profile_id FK
        INT bank_id FK
        INT category_id FK
        INT scheduled_item_id FK
        TEXT direction
        BOOL is_ant_expense
        INT amount_cents
        DATETIME date
        TEXT period_key
        INT installment_number
        BLOB encrypted_description
        BLOB encrypted_note
        TEXT uuid UK
        DATETIME deleted_at
    }
    SCHEDULEDITEMS {
        INT id PK
        INT profile_id FK
        TEXT kind
        INT bank_id FK
        INT category_id FK
        BLOB encrypted_name
        INT amount_cents
        INT day_of_month
        INT interval_months
        BOOL is_active
        INT total_installments
        DATETIME start_date
        TEXT card_last4
        TEXT uuid UK
        DATETIME deleted_at
    }
    TEMPLATES {
        INT id PK
        INT profile_id FK
        INT bank_id FK
        INT category_id FK
        TEXT direction
        BLOB encrypted_name
        INT amount_cents
        BLOB encrypted_description
        BLOB encrypted_note
        BOOL is_ant_expense
        INT usage_count
        TEXT uuid UK
        DATETIME deleted_at
    }

    %% ============ RATES ============
    EXCHANGERATES {
        INT id PK
        TEXT currency
        REAL rate_to_base
        DATETIME fetched_at
        TEXT source
    }

    %% ============ BUSINESS ============
    PRODUCTS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        BLOB encrypted_name
        BLOB encrypted_description
        TEXT sku
        TEXT barcode
        INT category_id FK
        INT cost_cents
        INT price_cents
        INT min_stock
        TEXT unit
        BOOL is_active
        DATETIME deleted_at
    }
    INVENTORYMOVEMENTS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        INT product_id FK
        TEXT type
        INT quantity
        INT unit_cost_cents
        DATETIME date
        TEXT reference_type
        INT reference_id
        BLOB encrypted_note
        DATETIME deleted_at
    }
    CUSTOMERS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        BLOB encrypted_name
        BLOB encrypted_phone
        BLOB encrypted_email
        BLOB encrypted_notes
        BOOL is_active
        DATETIME deleted_at
    }
    SALES {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        INT customer_id FK
        INT bank_id FK
        INT transaction_id FK
        DATETIME date
        INT subtotal_cents
        INT tax_cents
        INT total_cents
        BOOL is_paid
        DATETIME paid_date
        BLOB encrypted_notes
        DATETIME deleted_at
    }
    SALELINES {
        INT id PK
        INT sale_id FK
        INT product_id FK
        INT quantity
        INT unit_price_cents
        INT line_total_cents
    }
    SUPPLIERS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        BLOB encrypted_name
        BLOB encrypted_phone
        BLOB encrypted_email
        BLOB encrypted_notes
        BOOL is_active
        DATETIME deleted_at
    }
    PURCHASES {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        INT supplier_id FK
        INT bank_id FK
        INT transaction_id FK
        DATETIME date
        INT subtotal_cents
        INT tax_cents
        INT total_cents
        BOOL is_paid
        DATETIME paid_date
        BLOB encrypted_notes
        DATETIME deleted_at
    }
    PURCHASELINES {
        INT id PK
        INT purchase_id FK
        INT product_id FK
        INT quantity
        INT unit_cost_cents
        INT line_total_cents
    }
    SHIPMENTS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        INT sale_id FK
        TEXT carrier
        TEXT tracking_number
        BLOB encrypted_recipient_name
        BLOB encrypted_address
        BLOB encrypted_notes
        TEXT status
        INT cost_cents
        BOOL is_paid
        DATETIME shipped_date
        DATETIME estimated_delivery_date
        DATETIME delivered_date
        DATETIME deleted_at
    }
    SHIPMENTEVENTS {
        INT id PK
        INT shipment_id FK
        TEXT uuid UK
        TEXT status
        BLOB encrypted_note
        DATETIME created_at
    }

    %% ============ EXTRAS ============
    SAVINGSGOALS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        BLOB encrypted_name
        BLOB encrypted_notes
        INT target_cents
        INT bank_id FK
        DATETIME deadline
        BOOL is_active
        DATETIME deleted_at
    }
    SAVINGSCONTRIBUTIONS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        INT goal_id FK
        INT amount_cents
        DATETIME date
        BLOB encrypted_note
        DATETIME deleted_at
    }
    DEBTS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        BLOB encrypted_counterparty
        BLOB encrypted_notes
        TEXT direction
        INT principal_cents
        DATETIME date
        DATETIME due_date
        BOOL is_active
        DATETIME deleted_at
    }
    DEBTPAYMENTS {
        INT id PK
        INT profile_id FK
        TEXT uuid UK
        INT debt_id FK
        INT amount_cents
        DATETIME date
        BLOB encrypted_note
        INT transaction_id FK
        DATETIME deleted_at
    }
    ALERTLOG {
        INT id PK
        INT profile_id FK
        TEXT alert_key
        DATETIME shown_at
    }

    %% ============ RELACIONES ============
    PROFILES ||--o{ BANKS : "cascade"
    PROFILES ||--o{ CATEGORIES : "cascade"
    PROFILES ||--o{ SCHEDULEDITEMS : "cascade"
    PROFILES ||--o{ TEMPLATES : "cascade"
    PROFILES ||--o{ TRANSACTIONS : "cascade"
    PROFILES ||--o{ PRODUCTS : "cascade"
    PROFILES ||--o{ INVENTORYMOVEMENTS : "cascade"
    PROFILES ||--o{ CUSTOMERS : "cascade"
    PROFILES ||--o{ SALES : "cascade"
    PROFILES ||--o{ SUPPLIERS : "cascade"
    PROFILES ||--o{ PURCHASES : "cascade"
    PROFILES ||--o{ SHIPMENTS : "cascade"
    PROFILES ||--o{ SAVINGSGOALS : "cascade"
    PROFILES ||--o{ SAVINGSCONTRIBUTIONS : "cascade"
    PROFILES ||--o{ DEBTS : "cascade"
    PROFILES ||--o{ DEBTPAYMENTS : "cascade"
    PROFILES ||--o{ ALERTLOG : "cascade"

    CATEGORIES ||--o{ CATEGORIES : "parent_id set null"
    BANKS ||--o{ TRANSACTIONS : "bank_id set null"
    CATEGORIES ||--o{ TRANSACTIONS : "category_id set null"
    SCHEDULEDITEMS ||--o{ TRANSACTIONS : "scheduled_item_id set null"
    BANKS ||--o{ SCHEDULEDITEMS : "bank_id set null"
    CATEGORIES ||--o{ SCHEDULEDITEMS : "category_id set null"
    BANKS ||--o{ TEMPLATES : "bank_id set null"
    CATEGORIES ||--o{ TEMPLATES : "category_id set null"

    CATEGORIES ||--o{ PRODUCTS : "category_id set null"
    PRODUCTS ||--o{ INVENTORYMOVEMENTS : "cascade"

    CUSTOMERS ||--o{ SALES : "customer_id set null"
    BANKS ||--o{ SALES : "bank_id restrict"
    TRANSACTIONS ||--o{ SALES : "transaction_id set null"
    SALES ||--o{ SALELINES : "cascade"
    PRODUCTS ||--o{ SALELINES : "product_id restrict"

    SUPPLIERS ||--o{ PURCHASES : "supplier_id set null"
    BANKS ||--o{ PURCHASES : "bank_id restrict"
    TRANSACTIONS ||--o{ PURCHASES : "transaction_id set null"
    PURCHASES ||--o{ PURCHASELINES : "cascade"
    PRODUCTS ||--o{ PURCHASELINES : "product_id restrict"

    SALES ||--o{ SHIPMENTS : "sale_id set null"
    SHIPMENTS ||--o{ SHIPMENTEVENTS : "cascade"

    SAVINGSGOALS ||--o{ SAVINGSCONTRIBUTIONS : "cascade"
    BANKS ||--o{ SAVINGSGOALS : "bank_id set null"

    DEBTS ||--o{ DEBTPAYMENTS : "cascade"
    TRANSACTIONS ||--o{ DEBTPAYMENTS : "transaction_id set null"
```

## Relaciones y acciones de FK

| FK | Referencia | On delete |
|----|-----------|-----------|
| `banks.profile_id` | Profiles | CASCADE |
| `categories.profile_id` | Profiles | CASCADE |
| `categories.parent_id` | Categories | SET NULL |
| `scheduled_items.bank_id/category_id` | Banks/Categories | SET NULL |
| `templates.bank_id/category_id` | Banks/Categories | SET NULL |
| `transactions.bank_id/category_id/scheduled_item_id` | Banks/Categories/ScheduledItems | SET NULL |
| `products.category_id` | Categories | SET NULL |
| `inventory_movements.product_id` | Products | CASCADE |
| `sales.customer_id` | Customers | SET NULL |
| `sales.bank_id` | Banks | RESTRICT |
| `sales.transaction_id` | Transactions | SET NULL |
| `sale_lines.sale_id` | Sales | CASCADE |
| `sale_lines.product_id` | Products | RESTRICT |
| `purchases.supplier_id` | Suppliers | SET NULL |
| `purchases.bank_id` | Banks | RESTRICT |
| `purchases.transaction_id` | Transactions | SET NULL |
| `purchase_lines.purchase_id` | Purchases | CASCADE |
| `purchase_lines.product_id` | Products | RESTRICT |
| `shipments.sale_id` | Sales | SET NULL |
| `shipment_events.shipment_id` | Shipments | CASCADE |
| `savings_contributions.goal_id` | SavingsGoals | CASCADE |
| `savings_goals.bank_id` | Banks | SET NULL |
| `debt_payments.debt_id` | Debts | CASCADE |
| `debt_payments.transaction_id` | Transactions | SET NULL |
| `alert_log.profile_id` | Profiles | CASCADE |

> `ExchangeRates` es global (sin `profile_id`): las tasas son del sistema, no del
> perfil.

## Notas de diseño

1. **Soft-delete por `deletedAt`** en todas las entidades syncables (bancos,
   categorías, programaciones, plantillas, movimientos, productos, clientes,
   ventas, proveedores, compras, envíos, metas, aportes, deudas, pagos).
   Excepciones: `sale_lines`/`purchase_lines` (reemplazo físico), `shipment_events`
   (append-only), `alert_log` y `exchange_rates`.

2. **Transacciones ↔ programación = SET NULL, no CASCADE.** Si se borra un
   `ScheduledItems`, los movimientos históricos se conservan (huérfanos de
   `scheduled_item_id`). El trigger `trg_transactions_validate_update` permite
   editar cuotas huérfanas pero no desligar una compra viva (comentario 1727–1729).

3. **Venta/compra ↔ transacción = 1-1 opcional (`transaction_id` SET NULL).** Cada
   venta crea un ingreso y cada compra un egreso con el total; el `transaction_id`
   en la cabecera apunta al movimiento para poder revertirlo en `deleteSale` /
   `deletePurchase`.

4. **Inventario = suma de movimientos no eliminados**, no una columna de stock. El
   stock es derivado (`SUM(quantity)` con signo por `type`), lo que hace el borrado
   reversible por soft-delete de movimientos.

5. **Ahorro = suma de aportes**, sin columna `current_cents`: el avance se calcula
   sumando `SavingsContributions` no eliminadas; los retiros son importes
   negativos.

6. **Deudas = principal − suma de pagos**, con `DebtPayments.amount_cents` siempre
   positivo y vínculo opcional a un movimiento existente (`transaction_id`).

7. **Denormalización intencional:** `line_total_cents`, `subtotal_cents`,
   `tax_cents`, `total_cents` se congelan al guardar para que los reportes no
   cambien si luego se edita un precio/costo (ver `DB_ARCHITECTURE_REVIEW.md`).

8. **`period_key` YYYY-MM** se valida en Dart y en trigger (formato, mes 1–12);
   se usa para la unicidad de programaciones por período.
