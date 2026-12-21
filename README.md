<p align="center">
  <img src="docs/lumbung-mark.svg" width="72" alt="Lumbung logo">
</p>

<h1 align="center">Lumbung</h1>

<p align="center">
  <b>A household expense tracker with adaptive weekly budgets, a Telegram bot and receipt photos.</b><br>
  Go modular monolith · Next.js · PostgreSQL · spec-first
</p>

<p align="center">
  <a href="https://arroziqi.github.io/lumbung-showcase/"><b>▶ Open the live demo</b></a>
  &nbsp;·&nbsp;
  <a href="docs/architecture.md">Architecture</a>
  &nbsp;·&nbsp;
  <a href="docs/engineering.md">How it was built</a>
</p>

---

> **About this repository.** This is the public showcase of Lumbung: a clickable demo,
> screenshots and an engineering write-up. The application source code is private
> because a commercial version is in development; I am happy to walk through it in an
> interview.

## The problem

Indonesian households track spending in notebooks, spreadsheets or not at all. Monthly
budgets fail quietly: by the third week the money is gone and nobody saw it coming.
Recording has to be as fast as sending a chat message, and the budget has to react to
what was actually spent.

## What Lumbung does

| | |
|---|---|
| **Adaptive weekly budget** | A monthly budget is split into weekly targets. When a week is over or under, the remaining weeks are re-balanced automatically. Past targets are never rewritten. |
| **Record by chat** | Send `teh 10k, gula 15k` to the Telegram bot and it is recorded. Corrections (`harga teh 12k`, `kategori jajan`, `batal`), questions (`sisa minggu ini`) and a weekly recap work in the chat too. Family groups are supported. |
| **Receipt and transfer photos** | Photos of receipts, bank transfers and QRIS payments are read by a self-hosted OCR service and turned into entries. |
| **Paste or import** | Paste a receipt, a spreadsheet range or a WhatsApp export, or import CSV/XLSX with an Excel template and column mapping. |
| **Income, forecast and insights** | Income and savings rate, an end-of-period forecast that explains its own numbers, and rule-based findings ("kitchen spending is 30% above usual"). |
| **Household** | Owners and members, invitations, roles, categories, Bahasa Indonesia UI, light and dark themes. |

## Screenshots

| Overview | Telegram bot | Budget |
|---|---|---|
| <img src="docs/screenshots/overview-mobile.png" width="240" alt="Overview on a phone"> | <img src="docs/screenshots/bot-mobile.png" width="240" alt="Telegram bot replies"> | <img src="docs/screenshots/budget-mobile.png" width="240" alt="Monthly budget with weekly targets"> |

<img src="docs/screenshots/overview-desktop.png" alt="Overview on desktop">

| Transactions | Trends |
|---|---|
| <img src="docs/screenshots/transactions-desktop.png" alt="Transaction history with filters"> | <img src="docs/screenshots/trends-desktop.png" alt="Spending trends"> |

| Import | Design system |
|---|---|
| <img src="docs/screenshots/import-desktop.png" alt="Import wizard"> | <img src="docs/screenshots/design-system-desktop.png" alt="Design system style guide"> |

## Engineering highlights

- **Spec-first.** Product requirements, software requirements with numbered business
  rules, user stories with acceptance criteria, a glossary and 37 Architecture Decision
  Records were written before the code and change together with it.
- **Contract-first API.** 59 operations in OpenAPI 3.1; the web client's types are
  generated from the contract and the server is validated against it in tests.
- **Modular monolith in Go.** Seven bounded contexts (identity, household, ledger,
  budgeting, reporting, capture, notification), each with its own PostgreSQL schema and a
  public contract. Modules never reach into each other's tables, so any of them can be
  extracted into a service later.
- **Money done right.** Integer Rupiah everywhere, no floats. Totals and allocations are
  computed on the server only; the budget engine is pinned by golden test vectors.
- **An Indonesian entry parser.** Reads `10k`, `10rb`, `1,5jt`, `telur 2 kg @13k`,
  relative dates (`kemarin`, `tgl 30`), pasted receipts and tables, with explicit issues
  instead of silent guesses.
- **A Telegram bot that never double-counts.** Long polling with a session lock, an
  update log so each update is processed exactly once, a reply outbox with backoff, rate
  limits, and a fake Bot API for tests.
- **Rp0 running cost.** Self-hosted OCR, no paid services; a deliberate constraint
  recorded in an ADR.

## Quality

| | |
|---|---|
| Go tests | 400 test functions (unit + integration against PostgreSQL), fuzzing for file readers, a 10,000-transaction performance gate |
| Web tests | 193 unit tests (Vitest) |
| End-to-end | 33 Playwright journeys, each on a phone and a desktop viewport, with axe accessibility scans |
| CI | Format, vet, lint, vulnerability scan, coverage gates, contract checks, E2E on every pull request |

## Tech stack

**Backend:** Go 1.26, chi, pgx, goose migrations, sqlc, JWT with refresh-token rotation.
**Frontend:** Next.js 16, React 19, TypeScript, TanStack Query, Tailwind CSS 4, next-intl.
**Data:** PostgreSQL. **Integrations:** Telegram Bot API, self-hosted OCR (FastAPI + RapidOCR).
**Quality:** Playwright, Vitest, axe-core, golangci-lint, govulncheck, GitHub Actions.

## About the demo

The live demo is the clickable prototype used to design and review every screen before
it was built. It runs entirely in the browser with sample data (the fictional "Keluarga
Ani"), so nothing you type leaves your device. Use the toolbar at the top to switch
screen, phone or desktop size, light or dark theme, role, and empty, loading or error
states. The UI is in Bahasa Indonesia.

## Roadmap

- Budget periods that follow payday, meal plans and shopping lists, reminders by chat.
- An optional AI mode for the bot using the household's own model key, with the rule-based
  mode as the fallback.
- A multi-tenant enterprise edition.

## Ringkasan (Bahasa Indonesia)

Lumbung adalah aplikasi pencatat pengeluaran rumah tangga dengan target mingguan yang
menyesuaikan diri, bot Telegram, dan pembaca foto struk. Repositori ini berisi demo,
tangkapan layar, dan catatan teknis; kode sumbernya privat.

---

© 2026 Arroziqi. All rights reserved. The demo and images are shared for portfolio
viewing only.
