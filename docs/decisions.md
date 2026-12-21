# Architecture decisions

[← Back to the README](../README.md) · [Architecture](architecture.md) · [Engineering process](engineering.md)

Every decision that shapes structure, technology or behaviour across modules is recorded as
an **Architecture Decision Record** (ADR): context, the decision, the options considered with
pros and cons, consequences, and **when to revisit it**. There are 37. An accepted ADR is
never edited in meaning; a later ADR amends or supersedes it, so the history of a decision
stays readable.

```mermaid
xychart-beta
  title "ADRs accepted per day (35 of 37 have a recorded date)"
  x-axis ["25 Nov", "29 Nov", "30 Nov", "01 Dec", "02 Dec", "03 Dec", "06 Dec", "17 Dec", "21 Dec"]
  y-axis "ADRs" 0 --> 16
  bar [15, 3, 2, 3, 4, 2, 4, 1, 1]
```

| Accepted | ADRs | About |
| -------- | ---- | ----- |
| 25 Nov | 0001–0015 | Foundation: modular monolith, tenancy, money, schema per module, events, budget engine, API style, auth, frontend, monorepo, soft delete, zero-cost deployment, design as code, product name |
| 29 Nov | 0017–0019 | Native local environment, CI pipeline, API hosting |
| 30 Nov | 0020–0021 | End-to-end workflow with Playwright and Mailpit |
| 01 Dec | 0022–0024 | Test clock, WebP profile photos, accessibility checks |
| 02 Dec | 0025–0028 | Capture module, Telegram adapter, job runner, XLSX reader |
| 03 Dec | 0029–0030 | Fake Telegram Bot API, QR codes |
| 06 Dec | 0031–0034 | Budget periods, planning module, reminders, insights |
| 17 Dec | 0035 | Photo entry with self-hosted OCR |
| 21 Dec | 0036 | Telegram groups and invitations |
| — | 0037 | Chat understanding modes (*Proposed*) |

*ADR-0016 (profile photos stored in PostgreSQL) is also accepted; it was later amended by
ADR-0023.*

## Key decisions and why

| ADR | Decision | Why | Trade-off accepted |
| --- | -------- | --- | ------------------ |
| 0002 | **Modular monolith** with feature-sliced, extraction-ready modules | One deployable for a small team and a free host, while keeping service boundaries real | Discipline needed; enforced by Go `internal/` visibility and an architecture test |
| 0003 | **The household is the tenant**; every row has `household_id` | Spending belongs to a family, not to one person | Application-level filtering instead of database row-level security (kept as a later option) |
| 0004 | **Money as integer rupiah**, quantities as fixed-point decimals (sent as strings in JSON) | No rounding drift, ever; limits guarantee no `int64` overflow and exact values in JavaScript | Slightly more code than `float64` |
| 0005 | **One PostgreSQL schema per module**, no cross-schema foreign keys or joins | A module can move to its own database without untangling constraints | Cross-module consistency is checked in code |
| 0006 | **Contracts and in-process events** between modules | Explicit dependencies, no cycles; events for reverse needs | After-commit events are at most once; made safe by idempotent reconciliation |
| 0007 | **Day-proportional segments and lazy reconciliation** for the budget engine | Weeks crossing months handled exactly; no scheduler needed; self-healing | Rollovers use the data known when the next read happens |
| 0008 | **REST + OpenAPI 3.1, contract first**, household-scoped paths, `problem+json` errors | Client types are generated; responses are validated in tests; no drift | Every change starts in the contract |
| 0009 | **15-minute EdDSA JWT + rotating refresh sessions** with reuse detection | Stateless verification, revocable sessions, stolen refresh tokens detected | A session table and a same-origin proxy |
| 0010 | Next.js App Router, TanStack Query, Zod, **feature folders mirroring backend modules** | Same names everywhere; lint rules enforce feature boundaries | — |
| 0012 | **Soft delete and audit columns**; append-only revisions for budgets | Corrections are recorded, not erased (constitution P5) | Every read filters deleted rows (partial indexes) |
| 0013 | **Zero-cost deployment**: Vercel Hobby, Render Free, Neon Free, Gmail SMTP, no credit card | The personal phase must cost Rp0 | Cold starts mitigated by a keep-alive. The API host is still open: Render turned out to need a payment card even for its free tier (OQ-09) |
| 0014 | **Design as code**: tokens and a dependency-free clickable prototype in the repo | Every screen and state reviewed before building; tokens generate the app's CSS | The prototype is maintained alongside the app (it is the live demo) |
| 0017 | **Native local PostgreSQL**; each integration test gets its own migrated database | Real database behaviour without Docker; no shared state between tests | Developers install PostgreSQL |
| 0018 | **CI gates**: lint, race-detected tests, coverage ≥ 90 % for domain and kernel, vulnerability scan | Quality is automatic, not a review comment | Slower pipelines, path-filtered to compensate |
| 0022 | **A test-only clock** (`TEST_CLOCK`) | Week boundaries in E2E are deterministic | Refused at startup outside test mode |
| 0024 | **axe-core in every Playwright run**, any WCAG A/AA violation fails | Accessibility regressions are caught like bugs | No allow-list; exceptions need a written reason |
| 0025 | **A `capture` module** for parsing, drafts, import and chat; ledger stays the only writer | Fast-changing text and chat logic kept away from money code | One more contract surface |
| 0026 | **Telegram over long polling with a hand-written `net/http` client** | Works without a public address; commit-then-acknowledge for exactly-once | About six Bot API methods maintained in-house |
| 0027 | **In-process job runner with PostgreSQL advisory locks** | No second always-on service (not free); safe with several instances | Jobs share the API process |
| 0028 | **A minimal standard-library XLSX reader** (values only) | No big dependency for a small job; fuzz-tested | Formulas are read as their cached values |
| 0029 | **A fake Telegram Bot API inside the API** in test mode | The whole chat is covered by integration and E2E tests without Telegram | Test-only code, guarded by configuration |
| 0031 | **Household budget periods** (payday start day) instead of calendar months | Matches how Indonesian households are paid | Transition periods stored; past periods never recomputed |
| 0034 | **Rule-based insights and forecast**, computed on read, with golden vectors | Explainable numbers first (constitution P6) | Thresholds calibrated on real data before release |
| 0035 | **Photo entry through a self-hosted OCR service** | Rp0, financial screenshots stay private, the Go binary stays pure Go | A second small service; heuristics for row layout |
| 0036 | **Telegram groups linked to a household**, invitation links | Families already talk in a group | Group text is never stored |
| 0037 | **Chat understanding modes**: rules now, AI with the member's own key later (*Proposed*) | One seam (`Classify`), the rule-based mode stays the fallback | AI is optional and never required |

## What an ADR looks like

Each record has the same sections. As an example, the summary of ADR-0026 (Telegram):

| Section | Content |
| ------- | ------- |
| **Context** | Telegram is the first chat channel. The API runs on a machine without a public HTTPS address, so a webhook cannot reach it. Each update must be processed at most once; replies within 2 s; the token must stay secret; cost Rp0. |
| **Decision** | Adapter inside `capture`; a small `net/http` client; long polling under a PostgreSQL advisory lock; offset acknowledged after commit; replies from the outbox; webhook later by configuration; disabled mode without a token. |
| **Options considered** | `net/http` + long polling (chosen) · a third-party library · a webhook now · a separate gateway process, each with pros and cons. |
| **Consequences** | Works on a laptop with no network setup; repeats are harmless; tests never call Telegram. The bot answers only while the API runs. |
| **Revisit when** | The API gets a public address (switch to webhook) · WhatsApp is added (a second adapter on the same port) · more than about ten Bot API methods are needed. |

## Open questions are part of the process

When the documents do not answer a question, it is **not** guessed in code. It is written down
as an open question (`OQ-xx`) with options and a recommendation, and the product owner decides.
38 open questions have been raised so far; the answers became numbered decisions in the PRDs or
new ADRs. Examples:

| Question | Decision |
| -------- | -------- |
| Is a bare `10` in `kangkung 10` ten rupiah or ten thousand? | Measured on the real corpus: read as Rp10.000, with a visible note. |
| Should a fixed chat draft need a **Simpan** press? | No: it is recorded as soon as nothing blocks it, with **Batalkan**. |
| How should a week's status work when it spans two months? | The whole week's status follows the calendar; segment targets add up. |
| Which API host costs Rp0 without a card? | Still open; deployment is on hold until the features are complete. |
