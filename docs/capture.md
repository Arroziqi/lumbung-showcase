# Capture: the entry parser, photo entry and import

[← Back to the README](../README.md) · [Telegram bot](telegram-bot.md) · [Data model](data-model.md)

Lumbung accepts spending in the shapes people already have it: a chat message, a line in
a notes app, a pasted receipt, a spreadsheet range, a WhatsApp export, an Excel file, or a
photo of a receipt or a bank transfer. All of them flow through one module, **capture**,
and end in the same place: the **ledger**, which is the only module allowed to write a
transaction.

```mermaid
flowchart LR
  subgraph Inputs
    T1["Chat message<br/>(Telegram)"]
    T2["Typed or pasted text<br/>(web: Tulis atau tempel)"]
    T3["Photo<br/>(web or Telegram)"]
    T4["CSV / XLSX file,<br/>pasted range,<br/>WhatsApp export"]
  end
  OCR["Self-hosted OCR<br/>FastAPI + RapidOCR"]
  PH["Photo reader<br/>(pure rules)"]
  PA["Entry parser<br/>(pure function)"]
  IM["Import: mapping,<br/>preview, grouping"]
  D["Draft<br/>items + issues + notes"]
  LW["ledger<br/>TransactionWriter"]
  T1 --> PA
  T2 --> PA
  T3 --> OCR --> PH --> PA
  T4 --> IM --> PA
  PA --> D
  D -->|"no blocking issue,<br/>or user fixed it"| LW
```

## The entry parser

The parser reads Indonesian shopping notes the way people write them. It is a **pure
function**: it receives the text, a snapshot of the household's item history, the reference
date and the timezone, and returns a draft. It never reads a clock, the database or the
network, so every rule is a fast table test.

### Example: `teh 10k, gula 15k`

```mermaid
flowchart TD
  IN["teh 10k, gula 15k"] --> S["1. Split into items<br/>';' always, ',' when followed by a space<br/>(never inside 1,5jt)"]
  S --> I1["teh 10k"]
  S --> I2["gula 15k"]
  I1 --> TK1["2. Tokens<br/>name: teh<br/>amount: 10k → 10.000"]
  I2 --> TK2["2. Tokens<br/>name: gula<br/>amount: 15k → 15.000"]
  TK1 --> Q1["3. Quantity and unit<br/>none → 1 × unit from history, else pcs"]
  TK2 --> Q2["3. Quantity and unit<br/>none → 1 × unit from history, else pcs"]
  Q1 --> PB["4. Price basis<br/>one amount = line total"]
  Q2 --> PB
  PB --> DT["5. Date<br/>none → the day the message was sent"]
  DT --> CA["6. Category<br/>#tag → history → last used"]
  CA --> IS{"7. Any blocking issue?"}
  IS -->|"no"| REC["Record: 2 items, total Rp25.000<br/>reply 'Tercatat' + Batalkan"]
  IS -->|"yes, e.g. ambiguous_unit"| DRAFT["Draft with quick fixes<br/>recorded once fixed"]
```

### What it understands

| Kind | Examples | Read as |
| ---- | -------- | ------- |
| Amounts | `10k`, `10rb`, `24 ribu`, `1,5jt`, `Rp 24.000`, `24000` | rupiah; `,`/`.` as decimal only with a suffix |
| Bare small numbers | `kangkung 10` | **Rp10.000**, with the note "dibaca Rp10.000" (measured on real notes) |
| Quantity and unit | `2kg`, `500gr`, `setengah kilo`, `sekilo`, `selusin`, `2x` | 16 canonical units, Indonesian number words |
| Price basis | `telur 2 kg @13k`, `13k/kg`, receipt rows `2 3.500 7.000` | unit price vs line total, checked with `q × p = t` |
| Dates | `kemarin`, `kmrn`, `senin`, `tgl 30`, `30/11`, `30 nov 2026` | always the latest such day not in the future |
| Categories | `#makan`, `kategori jajan`, or learned from history | exact or unique prefix, ignoring case and `&` |
| Receipts | header, `TOTAL`, `DISKON -2.000`, cash register footer | header and footer recognised, discounts merged into items |
| Tables | Markdown, tab or `;` separated, with or without a header | header names in Indonesian and English, a fixed "Lumbung table" order |
| Notes app habits, WhatsApp exports | one message per group | each message becomes its own transaction |

### It never guesses silently

Every non-empty line ends up as an item, a recognised header/footer/date line, or an
explicit issue. **Blocking** issues stop recording until the user fixes them; **warnings**
are shown and do not.

| Issue | Severity | Example |
| ----- | -------- | ------- |
| `missing_amount`, `missing_name` | blocking | `teh` with no price |
| `ambiguous_amount` | blocking | two prices on one line that fit no pattern |
| `ambiguous_unit` | blocking | `bawang seperempat 10k`: ¼ of what? |
| `ambiguous_discount`, `ambiguous_date`, `future_date` | blocking | `besok`, two different dates |
| `unknown_category`, `missing_category` | blocking | `#makann` (closest names are listed) |
| `out_of_range`, `unparsed_line` | blocking | an amount above the limits |
| `columns_guessed` | blocking | a headerless table until the mapping is confirmed |
| `total_mismatch` | warning | the receipt says TOTAL 82.000, the items add up to 80.000 |
| `possible_duplicate` | warning | the same items and total on the same day already exist |

### How the parser is tested

- **39 parser vectors** (PV-001 … PV-039) from the specification, each a named test.
- A **corpus of real lines** from the household's notes, chats and receipts, with store,
  place and personal names removed. The test prints accuracy and fails below 90 %. It
  currently reads all 26 cases correctly; the rules were written from this corpus, so new
  real lines are the real test.
- The same corpus file is shared with the clickable prototype's parser, so the demo and the
  product behave alike.
- Performance: 50 lines parse in about 1–2 ms (the requirement is ≤ 50 ms).

## Photo entry

Most payments in the household are bank transfers and QRIS; the proof is a screenshot.
Photo entry turns a screenshot or a receipt photo into an entry, on the web and in Telegram.

```mermaid
sequenceDiagram
  autonumber
  actor M as Member
  participant W as Web app<br/>(or Telegram adapter)
  participant API as API: parseEntryPhoto
  participant O as OCR service<br/>FastAPI + RapidOCR, CPU only
  participant R as Photo reader<br/>(pure rules)
  participant P as Entry parser
  M->>W: picks a photo, caption "bensin"
  W->>W: shrink to ≤ 1600 px JPEG<br/>(Telegram: pick the size closest to 1600 px ≤ 1 MiB)
  W->>API: image ≤ 1 MiB + caption
  API->>API: check membership, check image type by content
  API->>O: POST /api/v1/ocr (10 s timeout)
  O-->>API: lines of text with scores
  API->>R: rows → kind → amount → date → payee
  R-->>API: "bensin 150000 17 Des 2026"
  API->>P: same parser as typed text
  P-->>API: draft
  API-->>W: draft (web: fills the entry form)
  Note over API,O: The image and the OCR text stay in memory for the request.<br/>They are never written to the database, files or logs.
```

The photo reader is a chain of small pure functions, each with its own test table:

```mermaid
flowchart LR
  L["OCR lines"] --> R1["Rows<br/>join 'Total Bayar' + 'Rp100.000';<br/>drop icon noise"]
  R1 --> R2{"Kind"}
  R2 -->|"berhasil, QRIS, rekening, bank name…<br/>and no cash register words"| PAY["Payment proof<br/>one entry for its total"]
  R2 -->|"≥ 2 item rows"| RCP["Shop receipt<br/>one item per row"]
  R2 -->|"neither"| UNK["Nothing read<br/>offer text mode"]
  PAY --> A["Amount: labelled total,<br/>skip fees, balance, cashback"]
  A --> DT["Date: first valid date,<br/>never in the future"]
  DT --> PY["Payee: Penerima, Merchant…"]
  RCP --> FIX["Fix glued words<br/>TELURAYAM1KG → TELURAYAM 1KG"]
  PY --> TXT["Composed text"]
  FIX --> TXT
  TXT --> PARSER["Entry parser"]
```

**Why self-hosted OCR?** It keeps the running cost at Rp0, keeps financial screenshots off
third-party services, and keeps the Go API a pure-Go static binary (no cgo). The OCR service
is a separate small Python project; the API pins its contract with client tests, and all
other tests use a fake OCR built into the API in test mode, so CI needs no Python.

## Import from CSV, XLSX, a pasted range or a WhatsApp export

```mermaid
flowchart TD
  U["1. Sumber<br/>upload a file ≤ 1 MiB or paste text,<br/>choose a default date"] --> RD{"Format"}
  RD -->|"XLSX"| X["Minimal XLSX reader<br/>Go standard library only,<br/>values only, guards against<br/>ZIP bombs and path tricks"]
  RD -->|"CSV, pasted range"| C["Delimited reader"]
  RD -->|"WhatsApp export"| WA["One group per message"]
  X --> MAP
  C --> MAP
  WA --> MAP
  MAP["2. Kolom<br/>mapping proposed from the header<br/>(nama, qty, harga, total, tanggal, toko…)"] --> PRE["3. Periksa<br/>preview: groups newest first,<br/>row issues, grand total,<br/>duplicate-file warning"]
  PRE --> ED["Fix cells in place,<br/>skip rows, merge or split groups"]
  ED --> PRE
  PRE --> OK["Simpan semua<br/>with an idempotency key"]
  OK --> RM["ledger.RecordMany<br/>all groups in ONE database transaction<br/>(all or nothing)"]
  RM --> DONE["Transaksi opens filtered<br/>to the imported dates"]
```

| Guarantee | How |
| --------- | --- |
| Nothing is saved before confirmation | The upload is kept server-side for 24 h; mapping and fixes travel with each preview request and are recomputed on confirm. |
| All or nothing | Confirm records every group through `RecordMany` in one database transaction. A test injects a failure after the ledger wrote and checks that nothing remains. |
| No double import | The confirm takes an idempotency key: a repeat returns the first result. A SHA-256 of the content warns when the same file comes again. |
| Fast enough | A 1.000-row preview takes about 30–35 ms locally (requirement ≤ 2 s). |
| Safe file reading | The XLSX and CSV readers are fuzz-tested in CI (30 s per target) and have 31 bad-file cases. |
| A template to start from | The import screen offers an XLSX/CSV template and a prompt that asks any AI assistant to convert notes into the accepted format. |

**Why a hand-written XLSX reader?** Imports need cell values only. Reading them with the Go
standard library (`archive/zip`, `encoding/xml`) avoids a large dependency for a small job,
and an architecture test keeps the readers on the standard library (ADR-0028).
