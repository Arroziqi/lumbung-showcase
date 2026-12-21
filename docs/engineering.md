# How it was built

## Spec-first, with decisions on record

The project started with documents, not code, and they still lead it:

- **Constitution** of non-negotiable rules (integer money, the server computes, past
  targets are never rewritten, budgets never block a transaction).
- **PRD and SRS** per MVP, with numbered requirements (e.g. `SRS-CHT-017`) and business
  rules (e.g. `BR-025` for chat corrections), traced to user stories and acceptance criteria.
- **37 Architecture Decision Records**: modular monolith, authentication and sessions,
  the budget engine, Telegram long polling, self-hosted OCR, Rp0 running cost, and more.
- **Open questions** are written down with options and a recommendation, then resolved by
  the product owner. Nothing is guessed.
- **Living documents.** The database schema, API contract and domain model are updated in
  the same pull request as the code.

## Contract-first API

Every API change starts in `openapi.yaml`. The web app's TypeScript types are generated
from it, and server responses are validated against it in tests, so the client and server
cannot drift apart.

## Delivery

Work is planned in milestones (M1–M18), each one pull request with its documents, code
and tests together, and merged only when CI is green:

| Phase | Result |
| ----- | ------ |
| MVP 1 | Ledger, households, adaptive weekly budget, reports |
| MVP 2 | Free-text and pasted entries, CSV/XLSX import, Telegram bot, price changes |
| MVP 3 (in progress) | Income, payday budget periods, trends, forecast, insights, photo entry, family groups |

## Testing

- Table-driven unit tests for the parser, budget engine and chat grammar.
- Integration tests against a real PostgreSQL for every module and use case.
- A fake Telegram Bot API and a fake OCR service, so chat and photo flows are tested end to end.
- Playwright journeys on phone and desktop viewports, with axe accessibility scans.
- Fuzzing for file readers and a 10,000-transaction performance gate.

## Design

A token-based design system (colors, type, spacing, light and dark) generates the web
app's CSS variables. Every screen was designed and reviewed in a clickable prototype,
with its empty, loading and error states, before it was built. That prototype is the live
demo.
