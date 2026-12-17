# Business Process Flows
Diagrams use Mermaid and render natively on GitHub.

## 1. In-store sale (online)
```mermaid
flowchart TD
    A[Cashier opens shift on terminal] --> B[Scan barcode]
    B --> C{Product and price found?}
    C -- No --> B
    C -- Yes --> D[Add line with price and tax]
    D --> E{More items?}
    E -- Yes --> B
    E -- No --> F[Apply discount if authorised]
    F --> G[Take payment: cash, M-Pesa, card, or split]
    G --> H{Payments equal total?}
    H -- No --> G
    H -- Yes --> I[BEGIN transaction]
    I --> J[Insert sale, lines, payments]
    J --> K[Insert stock movements and update balances]
    K --> L{Stock sufficient?}
    L -- No --> M[ROLLBACK and notify cashier]
    L -- Yes --> N[COMMIT]
    N --> O[Print receipt, queue fiscal document]
```

## 2. Goods receipt (supplier to warehouse or branch)
```mermaid
flowchart TD
    A[Procurement raises PO to supplier for a receiving location] --> B[Supplier delivers]
    B --> C[Clerk checks delivery against PO]
    C --> D{Batch-tracked items?}
    D -- Yes --> E[Capture batch number and expiry]
    D -- No --> F[Capture quantities]
    E --> F
    F --> G[Create GRN: accepted and rejected quantities]
    G --> H[Stock movements: RECEIPT, balances updated]
    H --> I{PO fully received?}
    I -- Yes --> J[PO status: CLOSED]
    I -- No --> K[PO status: PARTIALLY_RECEIVED]
    J --> L[Supplier invoice matched to PO and GRN]
    K --> L
```

## 3. Inter-location transfer (warehouse to branch)
```mermaid
sequenceDiagram
    participant BR as Branch manager
    participant WH as Warehouse clerk
    participant DB as Database
    BR->>DB: Create transfer request
    WH->>DB: Approve and dispatch
    DB->>DB: Movement TRANSFER_OUT at source, status IN_TRANSIT
    Note over DB: Stock is in transit, owned by neither location
    BR->>DB: Receive goods, enter counted quantities
    DB->>DB: Movement TRANSFER_IN at destination, status RECEIVED
    DB->>DB: Variance logged if received differs from dispatched
```

## 4. Return and refund
```mermaid
flowchart TD
    A[Customer presents receipt] --> B[Cashier finds original sale]
    B --> C{Within return policy and quantity not exceeded?}
    C -- No --> D[Reject return]
    C -- Yes --> E{Goods condition}
    E -- Resaleable --> F[Movement RETURN_IN to saleable stock]
    E -- Damaged --> G[Movement RETURN_DAMAGED to write-off]
    F --> H[Create return record linked to sale line]
    G --> H
    H --> I[Refund: cash or M-Pesa reversal, recorded as payment out]
    I --> J[Loyalty points reversed if applicable]
```

## 5. Offline sale and sync
```mermaid
sequenceDiagram
    participant T as Terminal (local store)
    participant API as Sync procedure
    participant DB as PostgreSQL
    Note over T: Internet down: sales continue against local price snapshot
    T->>T: Save sale with client_uuid and occurred_at
    Note over T: Internet restored
    T->>API: Send batch of queued sales
    API->>DB: Create sync_batch record
    loop each sale
        API->>DB: client_uuid already exists?
        alt duplicate
            DB-->>API: Skip, count as duplicate
        else new
            API->>DB: Insert sale, lines, payments, movements
            opt stock goes negative
                DB->>DB: Insert inventory_exception
            end
        end
    end
    API-->>T: Per-sale result (accepted, duplicate, rejected)
    T->>T: Mark synced sales
```

## 6. Shift and till reconciliation
```mermaid
flowchart LR
    A[Open shift with float] --> B[Sales and refunds during shift]
    B --> C[Close shift: cashier counts cash]
    C --> D[System computes expected cash = float + cash sales - cash refunds]
    D --> E{Counted = expected?}
    E -- Yes --> F[Shift reconciled]
    E -- No --> G[Variance recorded and reviewed by manager]
```
