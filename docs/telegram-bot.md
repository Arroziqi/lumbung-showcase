# The Telegram bot

[← Back to the README](../README.md) · [Capture: parser, photos, import](capture.md) · [Architecture](architecture.md)

Recording an expense is the most frequent action in Lumbung, so it has to be as fast as
sending a chat message. The bot lets a household member type `teh 10k, gula 15k` in
Telegram and have it recorded, corrected, cancelled or asked about, in a private chat or a
family group.

## What a member can do in the chat

| They send | The bot does |
| --------- | ------------ |
| `teh 10k, gula 15k` | Records one transaction with two items and replies with the total, the category it chose and buttons: **Batalkan**, **Ganti kategori**, **Jadikan pemasukan** |
| `bawang seperempat 10k` | Not sure about the unit → a **draft** with quick-fix buttons; recorded as soon as nothing blocks it (drafts expire after 24 h) |
| `harga teh 12k`, `kategori jajan`, `kemarin` | Corrects the last entry (or the one replied to) |
| `batal`, or a reply `batal` | Cancels it (a member may cancel their own; an owner may cancel anyone's) |
| `sisa minggu ini?`, `laporan bulan ini` | Answers from the same reports the web shows |
| `+8jt gaji` | Records income at once, category Gaji |
| `gaji 8jt` | Asks "Ini pemasukan?" with **Pemasukan** / **Pengeluaran** buttons |
| A photo of a receipt or a QRIS proof, optional caption `bensin` | Reads it with the self-hosted OCR and records it ([capture](capture.md#photo-entry)) |
| A CSV/XLSX file | Points to the web import, which has a preview |
| `/rekap nyala` | Weekly recap every Monday 07:00, household time |
| `/catat`, `/laporan`, `/kategori`, `/bantuan`, `/putus` | The `/` menu published with `setMyCommands` |

Anything else ("halo", a link, a sentence without an amount) is **not** recorded: the bot
says what it accepts and shows the menu. In a family group it stays silent instead.

## How a message becomes a transaction, exactly once

The API runs where it has no public HTTPS address (production deployment is on hold and it
must cost Rp0), so the bot uses **long polling**. The design guarantees that every Telegram
update has its effect **exactly once**, even if the process crashes or Telegram delivers the
same update again:

1. Only one API instance polls: it must hold a PostgreSQL **session advisory lock**.
2. The update, its effect (the transaction) and the reply are written in **one database
   transaction**.
3. The `update_id` is unique in the **update log**, so a redelivered update is a no-op.
4. The offset is acknowledged to Telegram **only after commit**, so an update is never lost.
5. Replies go to an **outbox** and are delivered and retried by a job, respecting
   Telegram's `retry_after`.

```mermaid
sequenceDiagram
  autonumber
  actor U as Member
  participant TG as Telegram Bot API
  participant P as Poller<br/>(holds advisory lock)
  participant C as capture: HandleUpdate
  participant PR as Entry parser<br/>(pure function)
  participant L as ledger: TransactionWriter
  participant DB as PostgreSQL
  participant J as Job: reply delivery<br/>(every 5 s)

  U->>TG: "teh 10k, gula 15k"
  P->>TG: getUpdates(offset, timeout=50)
  TG-->>P: update #1042
  P->>C: handle update #1042
  C->>DB: BEGIN
  C->>DB: INSERT update log (update_id 1042 UNIQUE)
  alt already in the log (redelivery)
    DB-->>C: conflict, so do nothing
  else first time
    C->>PR: parse(text, history, date sent, timezone)
    PR-->>C: draft: 2 items, Rp25.000, category Makan & Minum
    C->>L: Record(actor, draft, source=telegram)
    L->>DB: INSERT transaction + items (same DB transaction)
    C->>DB: INSERT reply into outbox
  end
  C->>DB: COMMIT
  P->>TG: next getUpdates(offset = 1043)<br/>acknowledged only after commit
  J->>DB: SELECT pending replies FOR UPDATE SKIP LOCKED
  J->>TG: sendMessage("Tercatat Rp25.000" + buttons)
  alt 429 Too Many Requests
    J->>DB: next attempt after retry_after
  else sent
    J->>DB: mark sent, keep message_id for replies like "batal"
  end
  TG-->>U: "✅ Tercatat Rp25.000"
```

After the commit, ledger publishes `TransactionRecorded`; budgeting re-balances if the date
is in an earlier week, and the web dashboard shows the new expense on its next refresh.

### Failure cases and what happens

| Failure | Behaviour |
| ------- | --------- |
| The process crashes after commit, before the reply is sent | The reply is in the outbox; the job sends it after restart. |
| The process crashes before commit | Nothing was stored and the offset was not acknowledged; Telegram delivers the update again. |
| Telegram delivers an update twice | The unique `update_id` makes the second one a no-op. |
| Two API instances run | Only the one holding the advisory lock polls; the other stays idle. |
| Telegram is down or returns 5xx | Exponential backoff 1 s → 30 s. |
| Bad bot token (401) | Logged once, polling stops, the rest of the API keeps running. |
| A reply cannot be delivered for 24 h, or 400/403 | Marked failed, never retried forever. |
| A member sends 30+ messages a minute | Rate-limited with one "terlalu cepat" reply. |

## How a message is understood

```mermaid
flowchart TD
  M["Incoming text"] --> L{"Sender linked<br/>to a household?"}
  L -->|no| LI["Reply: how to link<br/>(QR code on the web)"]
  L -->|yes| Q{"A question?<br/>sisa, laporan, pemasukan…"}
  Q -->|yes| A["Answer from reporting"]
  Q -->|no| K{"Cancel, correction<br/>or type switch?"}
  K -->|yes| T["Find the target: the replied-to message,<br/>else the open draft,<br/>else the last chat entry"]
  T --> AP["Apply through ledger<br/>(version check, one retry)"]
  K -->|no| G{"Greeting, thanks,<br/>menu word or a link?"}
  G -->|yes| MENU["Friendly reply + menu<br/>(silent in groups)"]
  G -->|no| E{"Has an amount<br/>or several lines?"}
  E -->|no| MENU
  E -->|yes| P["Entry parser"]
  P --> B{"Blocking issue?"}
  B -->|no| R["Record now<br/>+ Batalkan button"]
  B -->|yes| D["Draft + quick fixes<br/>recorded when fixed"]
```

This classification is one function with one test table. It is the seam for the optional
AI mode planned next (ADR-0037, *Proposed*): an AI model chosen and paid for by the member,
with this rule-based mode as the fallback when there is no key, an error or a timeout.

## Linking an account, and family groups

```mermaid
sequenceDiagram
  autonumber
  actor M as Member (web)
  participant W as Web app
  participant API as API (capture)
  participant TG as Telegram
  M->>W: Pengaturan → Integrasi → Hubungkan
  W->>API: createTelegramLinkCode
  API-->>W: one-time code, valid 10 minutes
  W-->>M: QR code and t.me/<bot>?start=<code>
  M->>TG: opens the link, presses Start
  TG->>API: /start <code> (through the poller)
  API->>API: check code, attempts ≤ 10 per hour
  API-->>TG: "Terhubung ke Keluarga Ani"
  W->>API: poll link status every 3 s
  API-->>W: linked
```

An owner can also send an invitation link to a member (valid 7 days, shareable on WhatsApp,
no phone number stored) and link **one family group** with a group code. In the group, only
messages from linked members of that household are read; everything else is ignored, and
the bot answers as a reply to the message so a busy group stays readable.

## Built to be tested without Telegram

Tests never call Telegram. In test mode a **fake Bot API runs inside the API** (ADR-0029),
so integration tests drive the real poller, and Playwright end-to-end tests send chat
messages and read the bot's replies through test-only endpoints:

- E2E-13 links an account through the fake bot, then unlinks it.
- E2E-14 sends `teh 10k`, sees it on the web dashboard, then presses **Batalkan**.
- E2E-15 turns the weekly recap on and receives it at the test clock's Monday.
- E2E-24 sends a QRIS photo with the caption `bensin` and finds it in Transaksi.
- E2E-25 links a family group and records a message sent in it.

A chat **authorization matrix** runs every chat path (record, question, cancel, correct,
buttons, recap, unlink) for an owner, a member, a linked user without a household and an
unlinked user, and fails if a row is missing. A performance test replies through the whole
app with a 10.000-transaction history: p95 about 29 ms locally, against a 2-second limit.

## Why no Telegram library?

The client is about six Bot API methods written on Go's standard `net/http` (ADR-0026).
Libraries usually bring their own polling loop, which does not fit the
"commit, then acknowledge" rule above. The bot token is read from configuration only and
never appears in logs or in errors returned upward; a test checks this.
