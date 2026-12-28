# The adaptive weekly budget engine

[← Back to the README](../../README.md) · [Overview](../overview.md) · [Architecture](../architecture.md)

The budget engine is the heart of Lumbung. It turns one monthly budget into weekly
targets and re-balances the weeks that are still ahead after every week, using what the
household actually spent. It is a set of **pure functions** with no database, no clock and
no network, pinned by **golden test vectors** written in the specification before the code.

**Read the source:** [`distribute.go`](../../code/services/api/internal/modules/budgeting/internal/domain/distribute.go)
· [`engine.go`](../../code/services/api/internal/modules/budgeting/internal/domain/engine.go)
· [tests](../../code/services/api/internal/modules/budgeting/internal/domain/engine_test.go)
· [specification](../../code/docs/04-domain/budget-engine.md)

> **In one sentence:** spend less this week and next week's target goes up; spend more and
> it goes down, but a week that is over is never rewritten.

## The rules (from the project constitution)

| Rule | What it means for the engine |
| ---- | ---------------------------- |
| **Targets inform, they never restrict** | A target is a recommendation. Spending above it is never blocked, hidden or shamed. |
| **History is immutable in meaning** | Closed weeks keep their target. Every change is appended as a revision, never overwritten. |
| **Truth from records** | Every target is derived from recorded transactions and stored budget snapshots, so it can be traced. |
| **Money is an integer** | Rupiah as `int64`. No floating point anywhere, not even for proportions. |
| **The server decides** | Allocations are computed on the API only; the web app shows them. |

## Concepts

A **week** runs Monday to Sunday. A **period** is the month (or, from MVP 3, the
household's payday period). Where a week crosses a period boundary it is cut into
**segments**, one in each period, so every period is covered exactly.

```mermaid
flowchart LR
  P["Period: November 2026"] --> S1["Nov 1<br/>1 day"]
  P --> S2["Nov 2–8<br/>7 days"]
  P --> S3["Nov 9–15<br/>7 days"]
  P --> S4["Nov 16–22<br/>7 days"]
  P --> S5["Nov 23–29<br/>7 days"]
  P --> S6["Nov 30<br/>1 day"]
  W["Week Nov 30 – Dec 6"] --> S6
  W --> D1["Dec 1–6<br/>6 days<br/>(December budget)"]
```

A segment's **status** follows the calendar in the household's timezone:

```mermaid
stateDiagram-v2
  [*] --> planned: budget created,<br/>segment starts in the future
  [*] --> current: budget created,<br/>segment contains today
  [*] --> untracked: budget created after<br/>the segment ended (target NULL)
  planned --> current: rollover<br/>(the week starts)
  current --> closed: the segment ends
  planned --> planned: re-balanced<br/>(budget changed, backdated expense)
  closed --> [*]: target frozen forever
  untracked --> [*]
```

## How a target is computed

`distribute(amount, segments)` splits an amount over segments **in proportion to their
days**, with the **largest-remainder method** so that the targets always add up to the
amount exactly, in whole rupiah:

1. `base = floor(amount × days / total_days)` for every segment.
2. The few rupiah left over go, one each, to the segments with the largest remainder
   (ties: the earlier segment).
3. Post-condition, checked by a property test with thousands of random inputs:
   **Σ targets = amount**, every target ≥ 0.

```mermaid
flowchart TD
  A["Event"] --> B{"Which operation?"}
  B -->|"budget created"| C["InitialAllocation<br/>distribute over current + planned segments"]
  B -->|"a new week starts"| D["Rollover<br/>close past weeks,<br/>distribute what is left<br/>over this week + later weeks"]
  B -->|"budget amount changed"| E["RebalanceFuture<br/>reserve the current week,<br/>distribute the rest over planned weeks"]
  B -->|"backdated expense<br/>in an earlier week"| E
  B -->|"expense in the current week"| F["No target moves<br/>(only the actual changes)"]
  C --> G["Append a revision for every<br/>target that changed"]
  D --> G
  E --> G
  G --> H[("weekly_allocations<br/>+ weekly_allocation_revisions")]
```

Every operation runs in one database transaction that first locks the budget row
(`SELECT … FOR UPDATE`), so concurrent edits end in the same state as if they had run one
after another. A concurrency test fires simultaneous changes and checks exactly that.

### Lazy reconciliation instead of a cron job

There is no scheduler that "closes the week at midnight". Before **every** budget read or
write, the engine runs an idempotent `Reconcile`: any planned segment whose start date has
passed is rolled over, in order. If nobody opens the app for three weeks, the three
rollovers happen in order on the next read, with the data known at that time. Running it
twice changes nothing the second time. This keeps the engine correct on a laptop that is
switched off, on a free host that sleeps, and with several API instances.

## Worked example (golden vectors TV-001 → TV-003)

February 2027 starts on a Monday and has exactly four full weeks. The household sets a
budget of **Rp2.000.000** on 20 January.

| When | What happened | W1 (1–7) | W2 (8–14) | W3 (15–21) | W4 (22–28) |
| ---- | ------------- | -------: | --------: | ---------: | ---------: |
| 20 Jan | Budget created: 2.000.000 ÷ 4 | **500.000** | 500.000 | 500.000 | 500.000 |
| 8 Feb | W1 spent **450.000** (50.000 under) → 1.500.000 left for 3 weeks | 500.000 🔒 | **516.667** | 516.667 | 516.666 |
| 15 Feb | W2 spent **550.000** → 1.000.000 left for 2 weeks | 500.000 🔒 | 516.667 🔒 | **500.000** | 500.000 |
| 22 Feb | W3 spent **700.000** → 300.000 left | 500.000 🔒 | 516.667 🔒 | 500.000 🔒 | **300.000** |

🔒 = closed, the target is frozen. Note the rounding on 8 February: 1.500.000 ÷ 3 cannot be
split evenly in rupiah, so the largest-remainder rule gives `516.667 + 516.667 + 516.666`,
which adds up to exactly 1.500.000.

**Spending vs target, week by week** (bars = what was spent, line = that week's target,
in thousands of rupiah):

```mermaid
xychart-beta
  title "February 2027: spent (bars) vs weekly target (line), Rp thousand"
  x-axis ["W1", "W2", "W3"]
  y-axis "Rp thousand" 0 --> 800
  bar [450, 550, 700]
  line [500, 516.667, 500]
```

**How the last week's target moved as the month went on:**

```mermaid
xychart-beta
  title "Target of week 4 after each re-balance, Rp thousand"
  x-axis ["Created 20 Jan", "After W1", "After W2", "After W3"]
  y-axis "Rp thousand" 0 --> 600
  bar [500, 516.666, 500, 300]
```

### Variations, also pinned by golden vectors

| Vector | Situation | Result |
| ------ | --------- | ------ |
| TV-004 | Budget raised to 2.400.000 on 17 Feb, W3 has 200.000 spent so far | W3 stays 500.000 (the current week is reserved); W4 = 2.400.000 − 1.000.000 − 500.000 = **900.000** |
| TV-005 | W1–W3 spent 2.100.000, over the whole budget | W4 = **0**, month remaining −100.000. Nothing is blocked. |
| TV-006 | Budget created on 18 Nov, mid-month, 900.000 already spent | Past segments are `NULL` (untracked), the 1.100.000 left is spread over the rest by days: 513.334, 513.333, 73.333 |
| TV-007 | A week split between November and December | Week target = 66.666 (Nov 30) + 600.000 (Dec 1–6) = **666.666** |
| TV-008 | Pure `distribute` | 100 over [7,7,7] days → [34,33,33]; 1000 over [1,6] → [143,857] |
| TV-009 | An expense of 100.000 added on 17 Feb but dated 5 Feb | W1 keeps 500.000, W3 keeps 500.000, only W4 moves: **400.000** |
| TV-011 | Nobody opens the app until 24 Feb | Four rollovers run in order on the next read; the same targets as TV-003; a second read changes nothing |

## Payday periods (MVP 3)

Many households are paid on the 25th, not the 1st. From MVP 3 a household can set a
**start day** (1–28); "month" then reads as "budget period" everywhere above, and with
start day 1 nothing changes (all twelve original vectors still pass unchanged).

```mermaid
gantt
  title Changing the start day from 1 to 25 on 9 Dec 2026 (TV-016)
  dateFormat YYYY-MM-DD
  axisFormat %d %b
  section Periods
  Current period, unchanged      :done,   p1, 2026-12-01, 2026-12-31
  Transition period, 24 days     :active, p2, 2027-01-01, 2027-01-24
  First period on the 25th       :        p3, 2027-01-25, 2027-02-24
```

A change never rewrites the period it was made in. If needed, a short **transition
period** bridges the gap, with a suggested budget pro-rated by days
(3.000.000 × 24 ÷ 30 = 2.400.000). Golden vectors TV-013 to TV-018 cover these cases.

*Status: the engine, storage and API for budget periods are built (milestone M12.3); showing
periods in the reports and the web app (M12.4) is next.*

## How it is tested

| Test | What it proves |
| ---- | -------------- |
| Golden vectors TV-001 … TV-018 | Each row of the specification table is a named, table-driven test. The numbers were re-computed by hand before the code was written. |
| Calendar vectors TV-C1 … TV-C6 | Segment math for month ends, leap years and timezones (e.g. 2026-11-30 17:30 UTC is already 1 December in Jakarta). |
| Property tests | `Σ distribute = amount`, no negative targets, and segment invariants for **every month from 2000 to 2100**. |
| Integration replays | TV-001 → TV-002 → TV-004 replayed through HTTP and PostgreSQL with a movable test clock. |
| Concurrency tests | Simultaneous budget changes and simultaneous reads produce the same rows as running them one by one. |
| End-to-end | A Playwright journey sets a budget and checks the weekly targets in the browser. |
