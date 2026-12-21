# Architecture

Lumbung is a **modular monolith**: one Go binary and one PostgreSQL database, split into
bounded contexts that talk only through public contracts. It is cheap to run (Rp0 in the
personal phase) and any module can be extracted into a service later.

```mermaid
flowchart LR
  subgraph Clients
    W[Next.js web app<br/>React 19 · TanStack Query]
    T[Telegram<br/>private chats and family groups]
  end
  subgraph API["Go API (one binary)"]
    direction TB
    H[HTTP layer<br/>chi · OpenAPI 3.1 contract]
    subgraph Modules
      ID[identity]
      HH[household]
      LG[ledger]
      BG[budgeting]
      RP[reporting]
      CP[capture<br/>parser · import · chat · photo]
      NT[notification]
    end
    J[in-process job runner<br/>recaps · cleanup · outbox]
  end
  DB[(PostgreSQL<br/>one schema per module)]
  OCR[Self-hosted OCR<br/>FastAPI + RapidOCR]
  W -- REST /api/v1 --> H
  T -- long polling --> CP
  H --> Modules
  CP -- photos --> OCR
  Modules --> DB
  J --> Modules
```

## Module rules

| Module | Owns |
| ------ | ---- |
| identity | users, sessions, refresh-token rotation |
| household | households, members, roles, invitations |
| ledger | categories, transactions, items, income |
| budgeting | monthly budgets, revisions, weekly allocations, budget periods |
| reporting | dashboard, weekly and monthly reports, trends, forecast, insights (read-only) |
| capture | entry parser, drafts, import, Telegram links and chat, photo entry |
| notification | outgoing email |

- A module never reads another module's tables or `internal/` package; it calls the
  other module's public contract (Go interface) wired at startup.
- Every household-scoped query filters by `household_id`, and every endpoint checks
  membership. An authorization suite walks every operation in the contract.
- Money is integer Rupiah. Totals, subtotals and allocations are computed on the server;
  the web app only previews.

## Key flows

**Recording by chat.** The bot long-polls Telegram under a database session lock, so only
one instance consumes updates. Each update is written to an update log in the same
transaction as its effect, which makes redelivery a no-op. Replies go to an outbox and are
sent with retries and backoff. A fake Bot API runs inside the API in test mode, so the
whole chat is covered by integration and end-to-end tests.

**Adaptive weekly budget.** A monthly budget is split into weekly segments. After each
week the engine re-balances the remaining weeks from what was actually spent. Revisions
are appended, never overwritten, so past targets stay as they were shown. The engine is a
pure function pinned by golden test vectors.

**Photo entry.** The image is shrunk in the browser (or picked from Telegram's sizes),
read by the self-hosted OCR service, and composed into entry text by explicit rules (payee,
amount, date, receipt rows). Nothing of the image is stored.
