<p align="center">
  <img src="docs/lumbung-mark.svg" width="72" alt="Lumbung logo">
</p>

<h1 align="center">Lumbung</h1>

<p align="center">
  <b>A household expense tracker with adaptive weekly budgets, a Telegram bot and receipt photos.</b><br>
  Go modular monolith · Next.js 16 · PostgreSQL · spec-first
</p>

<p align="center">
  <a href="https://arroziqi.github.io/lumbung-showcase/"><b>▶ Open the live demo</b></a>
  &nbsp;·&nbsp;
  <a href="code/README.md"><b>Read the code</b></a>
  &nbsp;·&nbsp;
  <a href="docs/overview.md">Overview</a>
  &nbsp;·&nbsp;
  <a href="docs/architecture.md">Architecture</a>
  &nbsp;·&nbsp;
  <a href="docs/quality.md">Quality</a>
</p>

---

> **About this repository.** This is the public showcase of Lumbung: a clickable demo,
> screenshots, an engineering write-up with diagrams, and a
> [**runnable excerpt of the real code**](code/README.md): the Go budget engine, the React
> budget screen, their tests and the agent instructions. The rest of the source is private
> because a commercial edition is planned; I am happy to walk through it in an interview.
> Every number on these pages was counted in the private repository on 21 December 2026,
> except in `code/`, which states its own.

## In 30 seconds

| | |
|---|---|
| **What** | A family records spending in seconds (web, Telegram chat, receipt photo, CSV/XLSX import) and gets weekly targets that re-balance themselves from what was actually spent. |
| **How** | One Go binary split into 7 bounded contexts with their own PostgreSQL schemas and public contracts; a Next.js client generated from an OpenAPI 3.1 contract. |
| **Proof** | 400 Go test functions, 193 web unit tests, 33 Playwright journeys on phone and desktop with accessibility scans, golden test vectors for the budget engine. |
| **Process** | A constitution, PRDs, 195 numbered requirements, 255 acceptance criteria and 37 ADRs written before the code, traced to the tests that prove them. |
| **Constraint** | Rp0 running cost: self-hosted OCR, no paid services, no credit card. |

```mermaid
flowchart LR
  subgraph In["How spending gets in"]
    A1["Web form<br/>+ Catat"]
    A2["Telegram<br/>teh 10k, gula 15k"]
    A3["Photo of a receipt<br/>or QRIS proof"]
    A4["CSV / XLSX /<br/>WhatsApp export"]
  end
  P["capture<br/>Indonesian entry parser<br/>(pure function)"]
  L[("ledger<br/>the only writer of<br/>transactions")]
  B["budgeting<br/>adaptive weekly targets"]
  R["reporting<br/>dashboard, reports,<br/>weekly recap"]
  A1 --> L
  A2 --> P
  A3 -->|"self-hosted OCR"| P
  A4 --> P
  P --> L
  L -->|"TransactionRecorded"| B
  L --> R
  B --> R
  R -->|"sisa minggu ini? · recap"| A2
```

## Documentation

| Page | What you will find |
| ---- | ------------------ |
| [**Code excerpt**](code/README.md) | Real Go and TypeScript/React code with its specification and tests, checked by CI |
| [Product overview](docs/overview.md) | The problem, the user journey, every feature with its real status, product principles |
| [Architecture](docs/architecture.md) | System context, module map and dependency rules, request lifecycle, events, jobs, deployment, evolution path |
| [Budget engine](docs/domain/budget-engine.md) | The adaptive weekly budget, with a worked example and charts of targets re-balancing |
| [Telegram bot](docs/telegram-bot.md) | Exactly-once message processing, failure cases, how a message is understood, family groups |
| [Capture](docs/capture.md) | The entry parser pipeline, photo entry with OCR, CSV/XLSX import |
| [Data model](docs/data-model.md) | Schema per module, ER diagrams, money and audit conventions, data lifecycle |
| [Security](docs/security.md) | Refresh-token rotation with reuse detection, tenant isolation, controls |
| [Quality](docs/quality.md) | Test pyramid with real counts, notable tests, performance, CI pipeline |
| [Delivery](docs/delivery.md) | Timeline M1–M18, scope per release, what is not done yet |
| [Engineering process](docs/engineering.md) | Source-of-truth hierarchy, traceability from PRD to test, how one change is made |
| [Decisions](docs/decisions.md) | The key ADRs and why they were chosen |

## What it does

| | |
|---|---|
| **Adaptive weekly budget** | A monthly budget is split into weekly targets by days. When a week ends over or under, the remaining weeks are re-balanced. Past targets are never rewritten. → [how it works](docs/domain/budget-engine.md) |
| **Record by chat** | Send `teh 10k, gula 15k` to the Telegram bot and it is recorded. Corrections (`harga teh 12k`, `kategori jajan`, `batal`), questions (`sisa minggu ini`) and a weekly recap work in the chat too, in private chats and family groups. → [the bot](docs/telegram-bot.md) |
| **Receipt and transfer photos** | Photos of receipts, bank transfers and QRIS payments are read by a self-hosted OCR service and turned into entries. → [photo entry](docs/capture.md#photo-entry) |
| **Paste or import** | Paste a receipt, a spreadsheet range or a WhatsApp export, or import CSV/XLSX with a template, column mapping and preview. |
| **Income and payday periods** | Income and savings rate; budget periods that start on payday (engine and API built). |
| **Household** | Owners and members, invitations, roles, categories, Bahasa Indonesia UI, light and dark themes. |

Designed in the prototype and next on the roadmap: spending trends, an end-of-period forecast
that explains its numbers, rule-based insights, meal plans and shopping lists, reminders by chat.
See [what is not done yet](docs/delivery.md#not-done-yet-stated-plainly).

## How the weekly budget adapts

February 2027, budget Rp2.000.000, four full weeks. Each week's spending moves the targets of
the weeks after it; closed weeks stay as they were.

```mermaid
xychart-beta
  title "Spent (bars) vs weekly target (line), Rp thousand"
  x-axis ["W1", "W2", "W3"]
  y-axis "Rp thousand" 0 --> 800
  bar [450, 550, 700]
  line [500, 516.667, 500]
```

| Week | Target | Spent | What happens next |
| ---- | -----: | ----: | ----------------- |
| W1 | 500.000 | 450.000 | 50.000 under → W2–W4 become 516.667 / 516.667 / 516.666 |
| W2 | 516.667 | 550.000 | over → W3–W4 become 500.000 each |
| W3 | 500.000 | 700.000 | 200.000 over → W4 becomes **300.000** |

These numbers are golden test vectors TV-001 to TV-003 in the specification; the engine is
tested against them.

## Screenshots

| Overview | Telegram bot | Budget |
|---|---|---|
| <img src="docs/screenshots/overview-mobile.png" width="240" alt="Overview on a phone"> | <img src="docs/screenshots/bot-mobile.png" width="240" alt="Telegram bot replies"> | <img src="docs/screenshots/budget-mobile.png" width="240" alt="Monthly budget with weekly targets"> |

<img src="docs/screenshots/overview-desktop.png" alt="Overview on desktop">

| Transactions | Trends (designed, not built yet) |
|---|---|
| <img src="docs/screenshots/transactions-desktop.png" alt="Transaction history with filters"> | <img src="docs/screenshots/trends-desktop.png" alt="Spending trends"> |

| Import | Design system |
|---|---|
| <img src="docs/screenshots/import-desktop.png" alt="Import wizard"> | <img src="docs/screenshots/design-system-desktop.png" alt="Design system style guide"> |

## Engineering highlights

- **Spec-first.** A constitution, PRDs, requirements with numbered business rules, user stories
  with acceptance criteria, a glossary and 37 Architecture Decision Records lead the code and
  change together with it. → [process](docs/engineering.md)
- **Contract-first API.** 59 operations in OpenAPI 3.1; the web client's types are generated
  from the contract and every server response is validated against it in tests.
- **Modular monolith in Go.** Seven bounded contexts (identity, household, ledger, budgeting,
  reporting, capture, notification), each with its own PostgreSQL schema and public contract.
  Boundaries are enforced by the compiler and an architecture test.
  → [architecture](docs/architecture.md) · [the rules in code](code/services/api/internal/archtest/rules.go)
- **Money done right.** Integer rupiah everywhere, no floats; totals and allocations computed on
  the server only; one shared fixture keeps the Go and web calculations identical.
- **An Indonesian entry parser.** Reads `10k`, `10rb`, `1,5jt`, `telur 2 kg @13k`, `kemarin`,
  `tgl 30`, pasted receipts and tables, with explicit issues instead of silent guesses.
- **A Telegram bot that never double-counts.** Long polling under an advisory lock, an update log
  in the same transaction as the effect, a reply outbox, and a fake Bot API for tests.
- **Rp0 running cost.** Self-hosted OCR, an in-process job runner, standard-library clients;
  each choice recorded in an ADR. → [decisions](docs/decisions.md)

## Quality

```mermaid
flowchart TB
  E["33 Playwright journeys × 2 viewports<br/>+ axe accessibility scans"]
  I["94 Go integration tests on real PostgreSQL<br/>contract validation · authorization matrix"]
  U["306 Go unit / use-case tests · 193 web unit tests<br/>golden vectors · property tests · fuzzing"]
  E --- I --- U
```

| | |
|---|---|
| Go tests | 400 test functions (unit and integration against PostgreSQL), fuzzing for file readers, a 10.000-transaction performance gate |
| Web tests | 193 unit tests (Vitest) |
| End-to-end | 33 Playwright journeys, each on a phone and a desktop viewport, with axe accessibility scans |
| CI | Format, vet, lint, race detector, coverage gates (domain and kernel ≥ 90 %), vulnerability scans, contract lint, generated-file drift, E2E on every pull request |

→ [Test pyramid, notable tests and the CI pipeline](docs/quality.md)

## Tech stack

**Backend:** Go 1.26, chi, pgx, goose migrations, sqlc, kin-openapi, JWT (EdDSA) with refresh-token rotation.
**Frontend:** Next.js 16, React 19, TypeScript, TanStack Query, Zod, Tailwind CSS 4, next-intl, openapi-fetch.
**Data:** PostgreSQL 18 (one schema per module). **Integrations:** Telegram Bot API (hand-written client), self-hosted OCR (FastAPI + RapidOCR).
**Quality:** Playwright, Vitest, axe-core, golangci-lint, govulncheck, Redocly, GitHub Actions.

## About the demo

The live demo is the clickable prototype used to design and review every screen before it was
built, including screens that are designed but not built yet. It runs entirely in the browser
with sample data (the fictional "Keluarga Ani"), so nothing you type leaves your device. Use the
toolbar at the top to switch screen, phone or desktop size, light or dark theme, role, and empty,
loading or error states. The UI is in Bahasa Indonesia.

## Ringkasan (Bahasa Indonesia)

Lumbung adalah aplikasi pencatat pengeluaran rumah tangga dengan target mingguan yang
menyesuaikan diri, bot Telegram, dan pembaca foto struk. Repositori ini berisi demo,
tangkapan layar, dokumentasi teknis bergambar, dan [cuplikan kode asli](code/README.md) yang
bisa dibaca dan dijalankan; selebihnya kode sumbernya privat.

---

© 2026 Arroziqi. All rights reserved. The demo, images and [code excerpt](code/NOTICE.md) are shared for portfolio viewing only; this is not open source.
