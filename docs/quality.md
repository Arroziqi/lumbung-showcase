# Quality: tests and CI

[← Back to the README](../README.md) · [Delivery](delivery.md) · [Engineering process](engineering.md)

The testing strategy has four goals, in this order:

1. **Financial numbers are provably correct** (golden vectors, property tests).
2. **No household can see another household's data** (authorization suite).
3. **The API behaves as its contract says** (contract tests).
4. **Critical journeys work end to end on a phone and a desktop** (Playwright).

## The test pyramid, with real counts

Counted in the private repository on 21 December 2026. A small part of these tests is public
and runs in this repository's own CI: see the [code excerpt](../code/README.md).

```mermaid
flowchart TB
  E2E["<b>End to end</b><br/>33 Playwright tests × 2 viewports (390×844 and 1440×900)<br/>real API + real PostgreSQL + Mailpit + fake Telegram + fake OCR<br/>axe accessibility scan of every screen"]
  INT["<b>Integration</b><br/>94 Go test functions on a real PostgreSQL<br/>every response validated against OpenAPI · authorization matrix per operation"]
  UNIT["<b>Unit, use case, adapter, architecture</b><br/>306 Go test functions (pure domain, fakes, fake clock, fuzzing)<br/>193 web tests (Vitest)"]
  E2E --- INT --- UNIT
  style E2E fill:#ECFDF7,stroke:#047860
  style INT fill:#D1FAE9,stroke:#047860
  style UNIT fill:#A7F3D4,stroke:#047860
```

| Level | Backend (Go) | Frontend | Runs |
| ----- | ------------ | -------- | ---- |
| Unit (pure) | `kernel` and every module's `domain`: table-driven, no mocks | `shared/lib`, feature models | every commit |
| Use case | module `app` with in-memory fakes and a fake clock | — | every commit |
| Integration | repositories and cross-module flows on real PostgreSQL; each test gets its own migrated database | components | every pull request |
| Contract | every HTTP response validated against the OpenAPI file | API types generated from the same file | every pull request |
| Authorization | a matrix per operation: anonymous, non-member, member, owner | — | every pull request |
| End to end | real API and database | Playwright, both viewports, axe scans | every pull request, the full suite |

**Go test functions by module** (400 in total; table-driven tests hold many cases each):

```mermaid
pie showData
  title Go test functions per module (400)
  "capture: parser, chat, import, photo" : 142
  "ledger" : 40
  "platform: http, db, auth, jobs" : 39
  "budgeting" : 38
  "identity" : 36
  "household" : 35
  "reporting" : 28
  "kernel: money, calendar" : 21
  "notification" : 11
  "bootstrap and architecture" : 10
```

## Tests worth knowing about

| Test | What it guards |
| ---- | -------------- |
| **Golden vectors** (TV-001 … TV-018, TV-C1 … TV-C6) | Every row of the budget-engine specification is a named test; numbers re-computed by hand first. Since 28 December 2026 [a test](../code/services/api/internal/archtest/vectors_test.go) fails when a row has none. [Read them](../code/services/api/internal/modules/budgeting/internal/domain/engine_test.go). |
| **Property tests** | `Σ targets = budget` for random inputs; segment rules for every month 2000–2100; random item lists checked against `math/big`. |
| **Amounts parity fixture** | One JSON file of money cases read by both a Go test and a web test, so the server and the form preview compute identical totals. It found a precision bug above 2^53 in the browser, fixed with `BigInt`. |
| **Parser vectors and a real corpus** | PV-001 … PV-039 plus real household lines; accuracy gate ≥ 90 %. |
| **Authorization gate** | Enumerates every operation in the contract; a static test fails if an operation or module has no authorization rows. |
| **Chat authorization matrix** | Every chat path × 4 kinds of sender, through the real poller and the fake Bot API. |
| **Concurrency** | Simultaneous budget changes and reads end as if run one by one; two owners demoting each other leave exactly one; an invitation link is accepted once. Removing the row lock makes the test fail. |
| **Exactly-once chat** | Redelivered updates and restarts produce no second transaction and no second reply. |
| **Fuzzing** | The XLSX and CSV readers (files from strangers), 30 s per target in CI. |
| **Architecture test** | Fails on a forbidden import between modules or layers. [Read it](../code/services/api/internal/archtest/rules.go). |
| **Performance gate** | 10.000 seeded transactions; p95 limits for the dashboard (300 ms), recording (200 ms), the chat reply (2 s), parsing (50 ms), a 1.000-row import preview (2 s). |
| **Accessibility** | axe-core WCAG 2.0/2.1 A and AA rules on every screen and state, both viewports; any violation fails. |
| **Test clock** | E2E runs at a fixed date so week boundaries are deterministic; refused outside test mode. |

### Measured performance (local, 10.000 transactions)

```mermaid
xychart-beta
  title "p95 latency as a share of its limit (%), lower is better"
  x-axis ["Dashboard", "Record expense", "Chat reply", "Parse 50 lines", "Import 1,000 rows"]
  y-axis "% of limit" 0 --> 10
  bar [1.3, 1.4, 1.5, 3.2, 1.8]
```

| Check | Limit | Measured p95 |
| ----- | ----: | -----------: |
| Dashboard | 300 ms | 3.8 ms |
| Record an expense | 200 ms | 2.8 ms |
| Chat reply through the whole app | 2 s | ≈ 29 ms |
| Parse 50 lines | 50 ms | ≈ 1.6 ms |
| Import preview, 1.000 rows | 2 s | ≈ 35 ms |

Production latency with a remote database will be measured after deployment.

## Continuous integration

Five GitHub Actions workflows, path-filtered so a change runs only what it touches. A pull
request is merged only when everything is green.

```mermaid
flowchart LR
  PR["Pull request<br/>or push to main"] --> F{"Changed paths"}
  F -->|"services/api, contracts"| API
  F -->|"apps/web, contracts, tokens"| WEB
  F -->|"contracts"| CON
  F -->|"web, api, contracts"| E2E

  subgraph API["api"]
    direction TB
    a1["gofmt"] --> a2["go vet"] --> a3["golangci-lint"] --> a4["go test -race<br/>unit + integration + archtest<br/>on PostgreSQL 18"] --> a5["coverage gates<br/>domain+kernel ≥ 90 %<br/>overall ≥ 75 %"] --> a6["govulncheck"] --> a7["fuzz readers<br/>30 s each"]
    p1["perf job<br/>10k transactions"]
  end
  subgraph WEB["web"]
    direction TB
    w1["generated files match<br/>(API types, design tokens)"] --> w2["typecheck, lint<br/>(feature boundaries, jsx-a11y),<br/>unit tests"] --> w3["build"] --> w4["pnpm audit<br/>no high/critical"]
  end
  subgraph CON["contract"]
    c1["Redocly lint<br/>recommended-strict,<br/>warnings fail"]
  end
  subgraph E2E["e2e"]
    direction TB
    e1["PostgreSQL + Mailpit<br/>service containers"] --> e2["build API and web"] --> e3["Playwright full suite<br/>both viewports + axe"] --> e4["report uploaded<br/>on failure"]
  end
  API --> M{"all green?"}
  WEB --> M
  CON --> M
  E2E --> M
  M -->|"yes"| MERGE["merge"]
  BK["backup (daily 02:00 WIB)<br/>pg_dump of production"]
```

Other details:

- **Generated-file drift check.** The web's TypeScript API types are generated from the OpenAPI
  file, and its CSS variables from the design tokens. CI regenerates both and fails if the
  committed files differ, so the client and the contract cannot drift apart.
- **Local CI is the same.** Integration tests run against a native local PostgreSQL (no Docker
  required), with the same `make check` the pipeline uses.
- **Release readiness documents** trace every `Must` requirement to the test that proves it.
  For MVP 2 that audit covered 68 `Must` and 3 `Should` requirements and found one rule that
  was specified but not implemented; it was added with tests before MVP 2 was called done.
