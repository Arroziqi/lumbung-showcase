# Delivery: from documents to MVP 3

[← Back to the README](../README.md) · [Engineering process](engineering.md) · [Quality](quality.md)

Lumbung was built in gated phases. Each phase starts only when the product owner approves the
previous one. Each milestone is split into small pull requests that carry their documents,
contract, code and tests together, and every feature pull request ships a Playwright journey.

## Timeline

```mermaid
gantt
  title Lumbung delivery, November–December 2026
  dateFormat YYYY-MM-DD
  axisFormat %d %b
  todayMarker off

  section MVP 1 Ledger and budget
  Phase 0 Constitution, PRD, SRS, ADRs     :done, p0, 2026-11-24, 2d
  Phase 1 Design system and prototype      :done, p1, 2026-11-25, 4d
  Phase 2 Foundation, CI, auth             :done, p2, 2026-11-29, 2d
  M1 Household                             :done, m1, 2026-11-30, 1d
  M2 Ledger                                :done, m2, 2026-11-30, 1d
  M3 Budget engine                         :done, m3, 2026-11-30, 2d
  M4 Reporting                             :done, m4, 2026-12-01, 1d
  M5 Hardening                             :done, m5, 2026-12-01, 1d
  M6 UI refinements                        :done, m6, 2026-12-01, 1d

  section MVP 2 Capture and chat
  Planning PRD, SRS, ADR 25–28             :done, q0, 2026-12-02, 1d
  M7 Parser and text entry                 :done, m7, 2026-12-03, 1d
  M8 CSV and XLSX import                   :done, m8, 2026-12-03, 1d
  M9 Telegram bot                          :done, m9, 2026-12-03, 2d
  M10 Questions and weekly recap           :done, m10, 2026-12-04, 1d
  M11 Hardening                            :done, m11, 2026-12-04, 1d

  section MVP 3 Money in and out
  Planning and prototype M12.0             :done, r0, 2026-12-06, 1d
  M12.1–12.3 Income, payday periods        :done, m12, 2026-12-06, 1d
  M17 Photo entry with OCR                 :done, m17, 2026-12-17, 1d
  M18.1–18.2 Groups, clearer bot           :done, m18, 2026-12-21, 1d
  M12.4 Periods in reports and web         :active, m124, 2026-12-22, 3d
  M13 Trends, forecast, insights           :m13, after m124, 5d
  M14 Meals and shopping                   :m14, after m13, 5d
  M15 Reminders by chat                    :m15, after m14, 3d
  M16 Hardening                            :m16, after m15, 3d
```

*Dates of finished work come from the merged pull requests. The bars after 21 December only
show the planned order; no dates are committed for them.*

## What each release contains

```mermaid
timeline
  title Scope by release
  MVP 1 : Households, members, roles, invitations by link and email
        : Ledger with items, quantities, units and price basis
        : Adaptive weekly budget with revisions
        : Dashboard, weekly and monthly reports
        : Authorization suite, performance gate, accessibility scans
  MVP 2 : Indonesian entry parser, pasted receipts and tables
        : CSV, XLSX, pasted range and WhatsApp import
        : Telegram bot with exactly-once processing
        : Corrections, questions, weekly recap, price changes
  MVP 3, in progress : Built - income and savings rate
                     : Built - payday periods in the engine and API
                     : Built - photo entry with self-hosted OCR
                     : Built - family groups and a clearer bot
                     : Designed - trends, forecast, insights, meals, reminders
```

| Milestone | Highlights | Proof |
| --------- | ---------- | ----- |
| M1 Household | invitations with row locks (a link works once), last-owner rule under concurrency | E2E-01, 06, 07, 08 |
| M2 Ledger | server-computed amounts, history with search, item suggestions ranked by a pure function | E2E-02, 03, 04 |
| M3 Budget engine | golden vectors first, then the API, then re-balancing on corrections | TV-001 … TV-012, E2E-05 |
| M4 Reporting | dashboard pace chart, weekly and monthly reports, top items | E2E-02, 04 |
| M5 Hardening | authorization gate from the contract, concurrency, 10k performance, axe, parity fixture | every requirement named by a test |
| M7–M8 | parser (39 vectors, real corpus), import with all-or-nothing confirm | E2E-10, 11, 12 |
| M9–M10 | job runner, Telegram adapter, links, recording, corrections, questions, recap | E2E-13, 14, 15 |
| M11 | chat authorization matrix, reply-time gate, MVP 2 traceability audit | 68 `Must` requirements traced |
| M12 | income kept out of spending everywhere; payday periods with transition periods | E2E-16, TV-013 … TV-018 |
| M17 | photo entry on the web and in Telegram | E2E-23, E2E-24 |
| M18 | family groups and invitations; a bot that says what it understands; import template | E2E-25, E2E-26 |

## Not done yet, stated plainly

| Item | State |
| ---- | ----- |
| M12.4 | Budget periods in the reports, the recap and the web (the engine and API are done) |
| M13 | Trends, end-of-period forecast, rule-based insights: specified and in the prototype, not built |
| M14 | Meal plans and shopping lists (a new `planning` module, ADR-0032): specified, not built |
| M15 | Reminders by chat (ADR-0033): specified, not built |
| M18.3 | Optional AI chat mode with the member's own key (ADR-0037, *Proposed*) |
| Phase 4 | Production deployment and a four-week real-usage pilot, on hold by the product owner until the features are complete |

## The project in numbers

```mermaid
xychart-beta
  title "Specification and verification artefacts"
  x-axis ["ADRs", "Business rules", "User stories", "API operations", "SRS requirements", "Acceptance criteria"]
  y-axis "count" 0 --> 280
  bar [37, 39, 51, 59, 195, 255]
```

| | |
| - | -: |
| Commits / merged pull requests | 229 / 58 |
| Documentation files under `docs/` | 76 |
| Go, excluding generated code / Go tests | ≈ 26.500 / ≈ 17.900 lines |
| Database migrations | 26 |
