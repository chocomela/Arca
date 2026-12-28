# Diagramas de flujo de uso

> Flujos principales de la app. `flowchart TD` con subgraphs para separar
> UI / servicio / repositorio / DB. Basados en el código actual de `lib/`.

## TOC
- [a) Onboarding](#a-onboarding)
- [b) Unlock](#b-unlock)
- [c) Nuevo gasto/ingreso](#c-nuevo-gastoingreso)
- [d) Pagar gasto fijo](#d-pagar-gasto-fijo)
- [e) Venta (business)](#e-venta-business)
- [f) Sync LAN](#f-sync-lan)
- [g) Backup export](#g-backup-export)
- [h) Deuda](#h-deuda)
- [i) Meta de ahorro](#i-meta-de-ahorro)
- [j) Reconciliación de banco](#j-reconciliación-de-banco)

---

## a) Onboarding

Crear perfil → PIN → código de recuperación → seed → home.

```mermaid
flowchart TD
    subgraph UI
        A[CreateFirstProfileScreen] --> B[Form: nombre + tipo + PIN]
        B --> C[Mostrar recovery code una sola vez]
        C --> D[Confirmar]
    end
    subgraph Servicio
        C --> E[ProfileController.createProfile]
        E --> F[CryptoService: salt + KEK + wrap master key]
    end
    subgraph DB
        F --> G[insert Profiles]
        G --> H[seed Banks/Categories]
    end
    H --> I[RootShell / Home]
```

Explicación: el PIN deriva una KEK que envuelve la master key; el código de
recuperación es un segundo camino de desbloqueo y se muestra una única vez.

---

## b) Unlock

Picker → PIN | recovery | biometric → sesión activa → home.

```mermaid
flowchart TD
    subgraph UI
        A[ProfilePickerScreen]
        A --> B{¿método?}
        B -->|PIN| C[UnlockDialog PIN]
        B -->|Recovery| D[UnlockDialog recovery]
        B -->|Biometric| E[Botón biometría]
    end
    subgraph Servicio
        C --> F[ProfileController.unlockWithPin]
        D --> G[unlockWithRecovery]
        E --> H[unlockWithBiometric]
        F & G & H --> I[ProfileSession activa]
    end
    subgraph DB
        F --> J[verify pinHash + lockout]
        G --> K[verify recoveryCodeHash]
        H --> L[retrieve master key secure storage]
    end
    I --> M[markProfileActiveAndUsed]
    M --> N[Home]
```

Explicación: el lockout por PIN (3 intentos) no aplica a biometría (bypass
documentado). `unlockWithRecovery` no requiere PIN previo.

---

## c) Nuevo gasto/ingreso

Home FAB → sheet → validación → repo → DB → refresh → charts.

```mermaid
flowchart TD
    subgraph UI
        A[Home FAB / Nuevo gasto] --> B[AddTransactionSheet]
        B --> C[validar monto > 0 y cuenta]
    end
    subgraph Servicio
        C --> D[TransactionsController.create]
        D --> E[FinancesRepository.createTransaction]
    end
    subgraph DB
        E --> F[trigger trg_transactions_validate_insert]
        F --> G[INSERT Transactions]
    end
    G --> H[refresh transactions + charts + home]
```

Explicación: el repositorio valida banco/categoría pertenecen al perfil; el
trigger refuerza dirección, importe y `period_key`.

---

## d) Pagar gasto fijo

Pending list → dialog → create tx → undo snackbar.

```mermaid
flowchart TD
    subgraph UI
        A[PendingListSection] --> B[Dialog confirmar fecha/cuenta/categoría]
        B --> C[Confirmar]
    end
    subgraph Servicio
        C --> D[ScheduledController.markFixedExpensePaid]
        D --> E[AppDatabase.markFixedExpensePaid]
    end
    subgraph DB
        E --> F[check ya registrado en período]
        F --> G[INSERT Transactions con period_key]
    end
    G --> H[Snackbar Deshacer]
    H -->|undo| I[deleteTransaction soft]
    G --> J[syncProfileNotifications]
```

Explicación: la unicidad `(profile, scheduled_item, direction, period_key)` con
índice parcial evita duplicados; el undo hace soft-delete del movimiento.

---

## e) Venta (business)

SaleForm → validar stock → tx atómica → refresh products.

```mermaid
flowchart TD
    subgraph UI
        A[SaleFormScreen] --> B[validar líneas y stock]
    end
    subgraph Servicio
        B --> C[SalesController.createSale]
        C --> D[FinancesRepository.createSale]
    end
    subgraph DB
        D --> E[db.transaction]
        E --> F[validar banco/cliente/productos]
        F --> G[validar stock por producto]
        G --> H[INSERT Sales + SaleLines + InventoryMovements(out)]
        H --> I[buscar/crear categoría Ventas]
        I --> J[INSERT Transactions income + vincular transaction_id]
    end
    J --> K[refresh products/stock + home]
```

Explicación: toda la venta es una única transacción SQL; si falla, no queda venta
huérfana ni stock descontado a medias. La validación de stock es en Dart (ver
BUGS B1).

---

## f) Sync LAN

Receive (QR) → Send (scan) → handshake → payload → merge → refresh.

```mermaid
flowchart TD
    subgraph Receptor
        A[LanReceiveScreen] --> B[LanSyncServer token + QR]
        B --> C[WebSocket hello/ok handshake]
        C --> D[recibir payload exportAll]
    end
    subgraph Emisor
        E[LanSendScreen] --> F[escanear QR con flutter_zxing]
        F --> G[LanSyncClient connect]
        G --> H[enviar payload + deviceId]
    end
    D --> I[SyncService.importMerge LWW por uuid]
    H --> I
    I --> J[refresh controllers]
```

Explicación: 3 intentos de token incorrecto apagan el server; LWW compara
`updatedAt` por `uuid`; las líneas de venta/compra se importan por `saleUuid`
(limitación B2).

---

## g) Backup export

Settings → export encrypted bytes → share sheet.

```mermaid
flowchart TD
    subgraph UI
        A[SettingsScreen: Exportar .finanzas] --> B[confirmar]
    end
    subgraph Servicio
        B --> C[FinancesRepository.exportToEncryptedBytes]
        C --> D[SyncService.exportAll + cifrar]
    end
    subgraph Salida
        D --> E[descargar archivo o share_plus]
    end
```

Explicación: el archivo cifra el payload JSON con la master key del perfil; solo
perfiles con el mismo `uuid` pueden importarlo.

---

## h) Deuda

Crear → pago → tx auto (income/expense) → summary.

```mermaid
flowchart TD
    subgraph UI
        A[DebtsScreen] --> B[DebtFormScreen crear]
        B --> C[DebtDetailScreen]
        C --> D[AddDebtPaymentSheet]
    end
    subgraph Servicio
        B --> E[DebtsController.create]
        D --> F[DebtsController.addPayment]
    end
    subgraph DB
        E --> G[INSERT Debts]
        F --> H[INSERT DebtPayments (vincular tx opcional)]
    end
    G & H --> I[resumen Me deben / Debo + progreso]
```

Explicación: `total_paid` se deriva sumando pagos no eliminados; el pago puede
vincular un movimiento existente (`transaction_id`) pero no crea uno nuevo por sí
mismo.

---

## i) Meta de ahorro

Crear → aportar → retirar → progress → summary.

```mermaid
flowchart TD
    subgraph UI
        A[SavingsGoalsScreen] --> B[SavingsGoalFormScreen crear]
        B --> C[SavingsGoalDetailScreen]
        C --> D[Aportar / Retirar sheet]
    end
    subgraph Servicio
        B --> E[SavingsController.create]
        D --> F[SavingsController.addContribution]
    end
    subgraph DB
        E --> G[INSERT SavingsGoals]
        F --> H[INSERT SavingsContributions +- amount]
    end
    G & H --> I[avance = SUM aportes / target]
```

Explicación: retiro es un aporte negativo; el avance se calcula sumando
contribuciones no eliminadas; `target_cents` se valida mayor que cero.

---

## j) Reconciliación de banco

Bank detail → real balance → diff → ajuste tx opcional.

```mermaid
flowchart TD
    subgraph UI
        A[Settings / banco] --> B[diálogo Reconciliar: saldo real]
    end
    subgraph Servicio
        B --> C[BanksController.reconcileBank]
        C --> D[FinancesRepository.reconcileBank]
    end
    subgraph DB
        D --> E[balancesByBank = initial + ingresos - egresos]
        E --> F[ajuste = real - calculado]
        F --> G[actualizar initial_balance_cents + last_reconciliation_*]
    end
```

Explicación: el ajuste se pliega en `initial_balance_cents` (sin movimiento de
ajuste); la doc de BUGS B5 propone registrar la diferencia como movimiento para
auditar.
