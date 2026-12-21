# Data model

[← Back to the README](../README.md) · [Architecture](architecture.md) · [Budget engine](domain/budget-engine.md)

One PostgreSQL database, **one schema per module**. A module's tables are touched only by
that module's repositories. Foreign keys exist **inside** a schema; references **across**
schemas are plain UUID columns checked in the application, so a schema can be moved to its
own database without cutting constraints. 26 migrations, each owned by its module and
tracked in that module's own `schema_migrations` table.

## Conventions

| Rule | Why |
| ---- | --- |
| Money is `BIGINT` rupiah | No floating point for money, anywhere (ADR-0004). Item subtotals are capped at Rp1.000.000.000 so every stored amount stays below 2^53 and is exact in JavaScript too. |
| Quantities are `NUMERIC(18,3)` | Exact decimals (0,5 kg), handled as fixed-point milli-units in Go. |
| IDs are UUID v7 | Sortable by time, safe to generate in the application. |
| Instants are `TIMESTAMPTZ` (UTC); reporting dates are `DATE` | A "day" is a calendar date in the household's timezone (`Asia/Jakarta` by default). |
| Financial rows are soft-deleted with audit columns | `created_by`, `updated_by`, `deleted_by`, timestamps; history stays traceable. |
| Every household-scoped table has `household_id`, and indexes start with it | Tenant isolation and fast per-household queries. |
| Optimistic locking with `version` on transactions | Two people editing the same entry: one wins, the other gets 409. |

## How the schemas reference each other

```mermaid
flowchart LR
  subgraph identity
    users
    sessions
    password_resets
    user_avatars
  end
  subgraph household
    households
    members
    invitations
  end
  subgraph ledger
    categories
    transactions
    transaction_items
  end
  subgraph budgeting
    monthly_budgets
    monthly_budget_revisions
    weekly_allocations
    weekly_allocation_revisions
    period_changes
  end
  subgraph capture
    channel_links
    telegram_updates
    outbox
    chat_drafts
    chat_entries
    imports
    import_records
    link_codes
    group_codes
    chat_groups
  end
  members -.->|"user_id (UUID, no FK)"| users
  transactions -.->|"household_id, created_by"| households
  monthly_budgets -.->|"household_id"| households
  channel_links -.->|"user_id"| users
  chat_entries -.->|"transaction_id"| transactions
  import_records -.->|"household_id"| households
```

Solid membership in a box = same schema (real foreign keys allowed). Dotted = a reference by
ID across schemas, validated in code. `reporting` and `notification` own no tables.

## identity and household

```mermaid
erDiagram
  USERS ||--o{ SESSIONS : "has"
  USERS ||--o{ PASSWORD_RESETS : "requests"
  USERS ||--o| USER_AVATARS : "has"
  HOUSEHOLDS ||--o{ MEMBERS : "has"
  HOUSEHOLDS ||--o{ INVITATIONS : "issues"

  USERS {
    uuid id PK
    varchar email "unique, case-insensitive"
    text password_hash "Argon2id"
    varchar full_name
    varchar locale "id-ID"
  }
  SESSIONS {
    uuid id PK
    uuid user_id FK
    uuid family_id "rotation family"
    char refresh_token_hash "SHA-256"
    timestamptz rotated_at
    timestamptz revoked_at
    timestamptz expires_at
  }
  PASSWORD_RESETS {
    uuid id PK
    uuid user_id FK
    char token_hash "SHA-256, 60 min, single use"
  }
  USER_AVATARS {
    uuid user_id PK
    bytea bytes "WebP, max 200 KB"
    char etag
  }
  HOUSEHOLDS {
    uuid id PK
    varchar name
    varchar timezone "IANA, Asia/Jakarta"
    char currency "IDR"
  }
  MEMBERS {
    uuid id PK
    uuid household_id FK
    uuid user_id "ref identity.users"
    varchar role "owner or member"
    timestamptz removed_at
  }
  INVITATIONS {
    uuid id PK
    uuid household_id FK
    varchar kind "link or email"
    char token_hash
    varchar status "pending, accepted, revoked, expired"
    timestamptz expires_at
  }
```

## ledger

```mermaid
erDiagram
  CATEGORIES ||--o{ TRANSACTIONS : "classifies"
  TRANSACTIONS ||--|{ TRANSACTION_ITEMS : "contains"

  CATEGORIES {
    uuid id PK
    uuid household_id "ref household"
    varchar name
    varchar kind "expense or income"
    boolean is_default
    timestamptz archived_at
  }
  TRANSACTIONS {
    uuid id PK
    uuid household_id "ref household"
    uuid category_id FK
    varchar type "expense or income"
    varchar source "web or telegram"
    date transaction_date
    bigint total_amount "sum of item subtotals"
    smallint item_count
    integer version "optimistic lock"
    uuid created_by "ref identity"
    timestamptz deleted_at "soft delete"
  }
  TRANSACTION_ITEMS {
    uuid id PK
    uuid transaction_id FK
    smallint position
    varchar name
    numeric quantity "18,3"
    varchar unit "kg, pcs, ikat..."
    varchar price_basis "unit or total"
    bigint unit_price
    bigint subtotal
  }
```

`total_amount` and `item_count` are kept equal to the items by a **deferred constraint
trigger**, checked at commit, as a last line of defence behind the domain code. The server
always computes amounts; totals sent by a client are ignored.

## budgeting

```mermaid
erDiagram
  MONTHLY_BUDGETS ||--|{ MONTHLY_BUDGET_REVISIONS : "history"
  MONTHLY_BUDGETS ||--|{ WEEKLY_ALLOCATIONS : "splits into"
  WEEKLY_ALLOCATIONS ||--|{ WEEKLY_ALLOCATION_REVISIONS : "history"

  MONTHLY_BUDGETS {
    uuid id PK
    uuid household_id "ref household"
    date period_start "the period key"
    date period_end "stored, never recomputed"
    bigint amount
    integer current_revision
  }
  MONTHLY_BUDGET_REVISIONS {
    uuid id PK
    uuid monthly_budget_id FK
    integer revision_number
    bigint amount
    uuid changed_by
  }
  WEEKLY_ALLOCATIONS {
    uuid id PK
    uuid monthly_budget_id FK
    date week_start "Monday"
    date segment_start
    date segment_end
    smallint day_count "1 to 7"
    bigint target_amount "NULL = untracked"
    varchar status "planned, current, closed"
  }
  WEEKLY_ALLOCATION_REVISIONS {
    uuid id PK
    uuid allocation_id FK
    integer revision_number
    bigint target_amount
    varchar reason "initial_allocation, week_rollover, budget_changed, transaction_correction"
    uuid triggered_by "NULL for a rollover"
  }
  PERIOD_CHANGES {
    uuid id PK
    uuid household_id
    date effective_from
    smallint start_day "1 to 28"
    date transition_end
  }
```

Allocations hold the **current** target; revisions hold **every change** with its reason. A
target that did not change gets no revision. Actual spending is never stored here: it is
always read from ledger, so there is one source of truth.

## capture

```mermaid
erDiagram
  TELEGRAM_UPDATES ||--o{ OUTBOX : "replies to"
  TELEGRAM_UPDATES ||--o| CHAT_ENTRIES : "recorded as"
  TELEGRAM_UPDATES ||--o| CHAT_DRAFTS : "or asked as"
  IMPORTS ||--o| IMPORT_RECORDS : "confirmed as"

  CHANNEL_LINKS {
    uuid user_id PK "ref identity"
    bigint telegram_user_id "unique"
    boolean recap_enabled
    date last_recap_week "catch-up state"
  }
  TELEGRAM_UPDATES {
    bigint update_id PK "unique: exactly-once"
    bigint chat_id
    text text "kept 30 days, linked users only"
    text outcome
  }
  OUTBOX {
    uuid id PK
    bigint update_id
    text method "sendMessage, editMessageText..."
    jsonb payload
    integer attempts
    timestamptz next_attempt_at
    timestamptz sent_at
    bigint sent_message_id "for replies like batal"
  }
  CHAT_DRAFTS {
    uuid id PK
    text text "entry text, never the OCR text"
    date ref_date "day the message was sent"
    jsonb fixes
    timestamptz expires_at "24 hours"
    uuid transaction_id "ref ledger, once recorded"
  }
  CHAT_ENTRIES {
    uuid transaction_id PK "ref ledger"
    bigint update_id
    text summary
    timestamptz cancelled_at
  }
  IMPORTS {
    uuid id PK
    text kind "csv, xlsx, paste, whatsapp"
    bytea content "max 1 MiB, 24 hours"
  }
  IMPORT_RECORDS {
    uuid id PK
    uuid idempotency_key
    integer transaction_count
    bigint total_amount
  }
  CHAT_GROUPS {
    bigint chat_id PK
    uuid household_id "unique: one group per household"
  }
```

*Simplified: the diagrams show the main columns only. Link and group codes, which are
short-lived and hashed, are left out.*

## Data lifecycle

| Data | Kept | Removed by |
| ---- | ---- | ---------- |
| Transactions, budgets, revisions | Forever (soft delete) | Never hard-deleted |
| Chat message text, replies, chat entries | 30 days | Hourly cleanup job |
| Chat drafts | 24 hours to act, row kept 7 days | Cleanup job |
| Import uploads | 24 hours | Cleanup job |
| Telegram link codes | 10 minutes valid, row kept 1 day (for the rate limit) | Cleanup job |
| Receipt photos and OCR text | **Never stored** | — |
| Production database | Daily `pg_dump` backup, kept 7 days | Scheduled GitHub Action |
