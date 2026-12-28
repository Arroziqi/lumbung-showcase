# Architecture

[← Back to the README](../README.md) · [Data model](data-model.md) · [Security](security.md) · [Decisions](decisions.md)

Lumbung is a **modular monolith**: one Go binary and one PostgreSQL database, split into
bounded contexts that behave as if they were separate services. It costs nothing to run in
the personal phase, and any module can be moved into its own service later without
rewriting the others.

## 1. System context

```mermaid
flowchart TB
  member(["Household member<br/>owner or member"])
  subgraph L["Lumbung"]
    web["Web app<br/>Next.js 16 · React 19"]
    api["API<br/>Go modular monolith"]
    db[("PostgreSQL<br/>one schema per module")]
  end
  tg["Telegram Bot API"]
  ocr["OCR service<br/>self-hosted, FastAPI + RapidOCR"]
  mail["Email (SMTP)"]
  wa["WhatsApp<br/>(future channel)"]
  member -->|"records and reviews spending"| web
  member -->|"chats, sends photos"| tg
  web -->|"HTTPS JSON, same origin /api/v1"| api
  api --> db
  api -->|"long polling, replies"| tg
  api -->|"reads photos"| ocr
  api -->|"invitations, password reset"| mail
  wa -.->|"later: second adapter,<br/>same chat logic"| api
```

| Container | Responsibility | Scales by |
| --------- | -------------- | --------- |
| Web app | Rendering, routing, forms, client validation, server-state cache, previews of totals | Stateless (CDN/edge or Node instances) |
| API | Authentication, authorization, business rules, calculations, persistence, chat, jobs | Stateless; several instances are safe (advisory locks for the poller and jobs) |
| PostgreSQL | Durable storage, one schema per module | Vertical first; a read replica for reporting later |
| OCR service | Reads text from one image; stores nothing | Optional; photo entry is off without it |

## 2. Module map and dependencies

```mermaid
flowchart TB
  subgraph API["services/api, one binary"]
    direction TB
    identity["identity<br/>users, sessions, avatars"]
    household["household<br/>households, members, invitations"]
    ledger["ledger<br/>categories, transactions, items, income"]
    budgeting["budgeting<br/>budgets, weekly allocations, periods"]
    reporting["reporting<br/>dashboard, reports, recap<br/>(read-only, no tables)"]
    capture["capture<br/>parser, drafts, import,<br/>Telegram, photos"]
    notification["notification<br/>email"]
    kernel[["kernel<br/>money, quantity, calendar, ids, errors"]]
    platform[["platform<br/>http, db, auth, events, jobs, clock, logging"]]
  end
  household -->|"UserDirectory"| identity
  identity -->|"Peers (profile photos)"| household
  budgeting -->|"SpendingReader"| ledger
  reporting -->|"SpendingReader, CategoryReader"| ledger
  reporting -->|"BudgetReader, AllocationReader"| budgeting
  capture -->|"TransactionWriter, HistoryReader"| ledger
  capture -->|"household of a user, Roster"| household
  capture -->|"user names"| identity
  capture -->|"OverviewReader, RecapReader"| reporting
  household -.->|"HouseholdCreated (sync, same tx)"| ledger
  ledger -.->|"TransactionRecorded / Changed / Deleted"| budgeting
  household -.->|"InvitationCreated"| notification
  identity -.->|"PasswordResetRequested"| notification
```

Solid arrows: "calls the public contract of". Dotted arrows: "publishes an event consumed
by". The rules that keep this map honest:

1. **No cycles** in synchronous dependencies; a reverse need uses an event.
2. **Nothing depends on `capture`**, and only `capture` depends on `reporting`.
3. **`kernel`** holds pure, business-agnostic primitives and imports nothing from the repo.
4. **`platform`** holds infrastructure and never imports a module.
5. A module **never reads another module's tables** and there are **no cross-schema foreign
   keys or joins**; references across modules are plain UUIDs checked in code.
6. These rules are **enforced by the compiler and a test**, not by convention: each module's
   private code lives under its own Go `internal/` folder, which other modules cannot import,
   and an architecture test ([`archtest`](../code/services/api/internal/archtest/rules.go)) fails the build on a forbidden import.

### Inside one module

Every module has the same shape, so it can be lifted out as a service:

```mermaid
flowchart LR
  subgraph M["modules/ledger"]
    direction LR
    root["module.go · contract.go · events.go<br/>(the only public API)"]
    subgraph INT["internal/ (private)"]
      http["adapters/http<br/>decode, map, status codes"]
      subs["adapters/subscribers<br/>event handlers"]
      pg["adapters/postgres<br/>repositories, sqlc queries"]
      app["app<br/>one use case per file + ports"]
      domain["domain<br/>entities, invariants,<br/>pure calculations"]
    end
    mig["migrations/<br/>schema 'ledger'"]
  end
  http --> app
  subs --> app
  pg --> app
  app --> domain
  root --> app
```

| Layer | May import | Must not import |
| ----- | ---------- | --------------- |
| `domain` | `kernel` | anything with I/O, `net/http`, `pgx`, other modules |
| `app` (use cases) | `domain`, `kernel`, other modules' public contracts, the `UnitOfWork` port | adapters, `net/http`, `pgx` |
| `adapters/http` | `app`, `kernel`, `platform/httpserver` | `adapters/postgres` |
| `adapters/postgres` | `app` ports, `domain`, `kernel`, `platform/database` | `adapters/http` |

## 3. Request lifecycle: recording an expense on the web

```mermaid
sequenceDiagram
  autonumber
  actor U as Member
  participant W as Next.js web app
  participant MW as API middleware chain
  participant AU as Auth + membership
  participant H as ledger HTTP adapter
  participant UC as RecordTransaction use case
  participant D as ledger domain
  participant R as Postgres repository
  participant DB as PostgreSQL
  participant B as Event bus
  participant BG as budgeting handler
  U->>W: + Catat: "telur 2 kg @13k"
  W->>MW: POST /api/v1/households/{id}/transactions<br/>(same origin, Bearer token)
  MW->>MW: request ID, recover, log, 1 MiB body limit, timeout
  MW->>AU: verify JWT (EdDSA)
  AU->>DB: one indexed query: active membership?
  AU-->>H: Actor{user, household, role, timezone}<br/>(non-member → 404)
  H->>UC: Execute(command)
  UC->>D: validate, compute subtotals and total<br/>(client totals are ignored)
  UC->>R: within UnitOfWork (one DB transaction)
  R->>DB: INSERT transaction + items<br/>WHERE household_id = actor's
  DB-->>R: committed
  UC->>B: TransactionRecorded (dispatched after commit)
  B->>BG: backdated into an earlier week?<br/>then re-balance future weeks
  H-->>W: 201 Created (response validated against OpenAPI in tests)
  W-->>U: toast "Tersimpan" with Batalkan
```

Every household-scoped request goes through the same four checks:

```mermaid
flowchart LR
  A["1. Authentication<br/>JWT → user_id<br/>else 401"] --> B["2. Membership<br/>user in household?<br/>else 404"]
  B --> C["3. Policy in the use case<br/>role and ownership rules<br/>else 403"]
  C --> D["4. Repository<br/>every query filters<br/>by household_id"]
```

Returning **404** (not 403) to non-members means another household's IDs cannot even be
probed. An authorization suite walks every operation in the OpenAPI contract and fails if one
has no test.

## 4. How modules talk

| Mechanism | When | Example |
| --------- | ---- | ------- |
| **Synchronous contract** (Go interface + DTOs) | A module needs data or an action from another, now | budgeting asks ledger `Actual(household, from, to)` |
| **Event, sync in transaction** | Atomicity is required; the allowed handlers are listed explicitly | ledger seeds default categories inside the same transaction that creates a household |
| **Event, after commit** (default) | Side effects that may lag a moment | budgeting re-balances after `TransactionRecorded`; notification emails an invitation |
| **Module-local outbox** | A side effect must never be lost | chat replies (see [Telegram bot](telegram-bot.md)) |

A lost after-commit event cannot corrupt budgets: the budget engine re-checks its state on
every read ([lazy reconciliation](domain/budget-engine.md#lazy-reconciliation-instead-of-a-cron-job)).

## 5. Background work without a second process

```mermaid
flowchart LR
  subgraph APIP["API process"]
    R["platform/jobs runner"]
    J1["capture.reply-retry<br/>every 5 s"]
    J2["capture.weekly-recap<br/>every 5 min, catch-up"]
    J3["capture.cleanup<br/>hourly"]
    POLL["Telegram poller"]
  end
  R --> J1
  R --> J2
  R --> J3
  J1 & J2 & J3 -->|"pg_try_advisory_xact_lock(job name)"| DB[("PostgreSQL")]
  POLL -->|"session advisory lock"| DB
```

Each run is one database transaction holding a lock named after the job, so with several API
instances a job still runs once. Jobs decide what to do from stored state ("recap not yet
sent for last week"), never from "the timer fired", so a laptop that was off simply catches
up (ADR-0027).

## 6. Deployment plan at Rp0

```mermaid
flowchart LR
  user(("Browser")) -->|"https"| web["Vercel Hobby<br/>Next.js<br/>rewrite /api/v1/* →"]
  web -->|"HTTPS"| api["Go API container<br/>(distroless image)<br/>free host: open question"]
  ping["Uptime monitor<br/>GET /healthz every 10 min"] -.-> api
  api --> pg[("Neon Free<br/>PostgreSQL")]
  api --> smtp["Gmail SMTP"]
  api -.-> ocr["OCR service<br/>(next to the API)"]
  gh["GitHub Actions<br/>daily pg_dump backup"] -.-> pg
```

- The browser only talks to the web origin; `/api/v1/*` is proxied, so the refresh cookie is
  first-party and no CORS is needed.
- No credit card on any provider. This constraint is recorded in an ADR and decided several
  choices (OCR, job runner, long polling).
- The API host is still an open question (OQ-09): Render turned out to ask for a payment
  card even for its free tier, which the no-card rule forbids. Vercel and Neon projects exist.
- *Status:* production deployment is deliberately on hold by the product owner until the
  feature set is complete. During the build the API runs locally against native PostgreSQL;
  CI runs everything on every pull request. Switching Telegram from long polling to a webhook
  is a configuration change once the API has a public address.

## 7. Evolution path

```mermaid
flowchart LR
  S0["S0 now<br/>modular monolith,<br/>in-process events,<br/>one DB, schema per module"] --> S1["S1<br/>outbox + worker process<br/>(chat replies already use<br/>a module-local outbox)"]
  S1 --> S2["S2<br/>extract a module<br/>e.g. capture as the<br/>channel gateway"]
  S2 --> S3["S3<br/>reporting gets its own<br/>read model from events"]
```

Each step needs an ADR showing its trigger was actually observed. The extraction playbook is
already written: copy the module folder, give it its own `main.go`, move its schema (there are
no foreign keys to cut), swap the in-process contract for a client with the same interface,
and route its paths at the gateway.

## 8. Quality attributes

| Attribute | Scenario | Response |
| --------- | -------- | -------- |
| Correctness | An owner changes the budget while a member records an expense | A row lock on the budget serializes re-balances; the final state equals running them one after another (tested). |
| Security | A member of household A asks for a transaction of household B | Membership middleware answers 404; the repository also filters by `household_id`. |
| Reliability | The process crashes between saving a chat entry and replying | The reply is in the outbox; it is sent after restart. |
| Performance | Dashboard with 10.000 transactions | p95 3.8 ms locally (limit 300 ms); recording p95 2.8 ms (limit 200 ms). Checked in CI. |
| Modifiability | Adding income in MVP 3 | Extended ledger's type and the reports; no other module's domain changed. |
| Extractability | Moving notification to a service | Replace the in-process subscriber with a broker consumer; household is unchanged. |
