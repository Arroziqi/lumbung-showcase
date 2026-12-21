# Product overview

[← Back to the README](../README.md) · [Architecture](architecture.md) · [Live demo](https://arroziqi.github.io/lumbung-showcase/)

## The problem

Indonesian households track spending in notebooks, spreadsheets, chat messages to
themselves, or not at all. Monthly budgets fail quietly: by the third week the money is gone
and nobody saw it coming. Two things have to be true for a tracker to survive daily life:

1. **Recording must be as fast as sending a chat message**, in the shape people already
   have the information (a note, a receipt, a transfer screenshot).
2. **The budget must react to what was actually spent**, week by week, without nagging or
   blocking anyone.

## Who it is for

| Person | Needs |
| ------ | ----- |
| **Owner** (usually whoever manages the household money) | Sets the monthly budget, manages categories and members, sees where the money went |
| **Member** (partner, family) | Records spending in seconds from the phone or a chat, checks "how much is left this week" |

Everything belongs to the **household**, not to one person, and the product is built for the
Indonesian context: Bahasa Indonesia UI, rupiah, `Asia/Jakarta`, and the way people write
amounts (`10k`, `15rb`, `1,5jt`).

## A week with Lumbung

```mermaid
flowchart LR
  subgraph MON["Monday"]
    direction TB
    m1["Owner sets this month's<br/>budget on the web"] --> m2["Weekly targets appear<br/>for every week"]
  end
  subgraph DAY["Every day"]
    direction TB
    d1["Member sends<br/>teh 10k, gula 15k<br/>to the bot"] --> d2["Bot replies<br/>Tercatat Rp25.000"]
    d2 --> d3["Member photographs<br/>a receipt"]
    d3 --> d4["Member fixes it by chat:<br/>kategori jajan"]
  end
  subgraph MID["Mid-week"]
    direction TB
    w1["Member asks<br/>sisa minggu ini?"] --> w2["Dashboard shows the pace<br/>against the target"]
  end
  subgraph NEXT["Next Monday"]
    direction TB
    n1["Weekly recap<br/>arrives at 07.00"] --> n2["Next week's target<br/>re-balances by itself"]
  end
  MON --> DAY --> MID --> NEXT
```

## Features and their status

| Area | Feature | Status |
| ---- | ------- | ------ |
| **Household** | Households, owners and members, invitations by link and email, roles, timezone | ✅ Built (MVP 1) |
| **Ledger** | Expenses with items, quantities, units, unit price or line total; categories; history with search and filters; item and price suggestions | ✅ Built (MVP 1) |
| **Budget** | Monthly budget split into adaptive weekly targets, re-balanced every week, full revision history | ✅ Built (MVP 1) |
| **Reports** | Dashboard with pace chart, weekly and monthly reports, top items, price changes | ✅ Built (MVP 1–2) |
| **Text entry** | Free text and pasted receipts or tables on the web, with issues shown instead of guesses | ✅ Built (MVP 2) |
| **Import** | CSV, XLSX, pasted spreadsheet ranges, WhatsApp exports, with mapping, preview and all-or-nothing save | ✅ Built (MVP 2) |
| **Telegram bot** | Record, correct, cancel, ask questions, weekly recap; exactly-once processing | ✅ Built (MVP 2) |
| **Income** | Income entries, savings rate, "sisa uang" by chat | ✅ Built (MVP 3) |
| **Payday periods** | Budget period starting on any day 1–28, with transition periods | 🟡 Engine and API built; reports and web next |
| **Photo entry** | Receipts, bank transfers and QRIS proofs read by self-hosted OCR, on the web and in Telegram | ✅ Built (MVP 3) |
| **Family groups** | One Telegram group per household, invitation links for members | ✅ Built (MVP 3) |
| **Trends, forecast, insights** | 12-period trends, an end-of-period forecast that explains itself, rule-based findings | 🎨 Designed in the prototype, not built yet |
| **Kitchen** | Recipes, meal plans, shopping lists ticked by purchases | 🎨 Designed in the prototype, not built yet |
| **Reminders** | Menu, shopping and target alerts by chat | 📝 Specified, not built yet |
| **AI chat mode** | Optional, with the member's own model key; rules stay the fallback | 📝 Proposed (ADR-0037) |

The [live demo](https://arroziqi.github.io/lumbung-showcase/) is the clickable prototype, so
it also shows the designed-but-not-built screens (Tren, Dapur, forecast cards).

## Product principles (from the constitution)

```mermaid
mindmap
  root((Lumbung))
    P1 Frictionless recording
      fastest path in every channel
      chat, paste, photo, import
    P2 Household first
      data belongs to the household
      owners and members
    P3 Targets inform, never restrict
      no blocking
      no shaming
    P4 Truth from records
      every number traceable
      server computes
    P5 History is immutable
      revisions, not overwrites
      soft delete
    P6 Progressive intelligence
      rules first
      AI on top, optional
    P7 Indonesian context
      id-ID, IDR, Asia/Jakarta
      10k, 15rb, 1,5jt
```

## Screens

| Overview (phone) | Budget | Telegram bot |
|---|---|---|
| <img src="screenshots/overview-mobile.png" width="240" alt="Overview on a phone"> | <img src="screenshots/budget-mobile.png" width="240" alt="Monthly budget with weekly targets"> | <img src="screenshots/bot-mobile.png" width="240" alt="Telegram bot replies"> |

| Import wizard | Design system |
|---|---|
| <img src="screenshots/import-desktop.png" alt="Import wizard"> | <img src="screenshots/design-system-desktop.png" alt="Design system style guide"> |

## Glossary

| Term | Meaning |
| ---- | ------- |
| Household | The tenant: a family sharing a budget |
| Transaction | One expense (or income) with one or more items, on one date, in one category |
| Item | A line of a transaction: name, quantity, unit, unit price or line total |
| Period | The month, or from MVP 3 the household's payday budget period |
| Segment | The part of a week that falls inside one period |
| Target | The recommended spending for a segment or week; never a limit |
| Rollover | The moment a new week starts and the remaining budget is re-balanced |
| Draft | Parsed entry text not yet recorded, with its issues |
| Issue | A problem found by the parser; *blocking* issues stop recording, *warnings* do not |
