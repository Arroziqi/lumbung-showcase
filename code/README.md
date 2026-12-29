# Lumbung: a code excerpt you can read and run

[![Code excerpt](https://github.com/Arroziqi/lumbung-showcase/actions/workflows/code-excerpt.yml/badge.svg)](https://github.com/Arroziqi/lumbung-showcase/actions/workflows/code-excerpt.yml)

[← Back to the showcase](../README.md) · [Budget engine explained](../docs/domain/budget-engine.md) · [Quality](../docs/quality.md)

This folder holds real code from Lumbung's private repository: the budget engine in Go, the
budget screen in TypeScript and React, and the documents and agent instructions they were built
from. The paths are the same as in the private repository. It was copied on 29 December 2026
from commit `6e63532`, and the agent definitions and hooks from the later commit `ad8a10c`;
[what was changed](#what-differs-from-the-private-repository) is listed below.

> **All rights reserved. Published for review only, not open source.** See [NOTICE.md](NOTICE.md).

## Where to start

| If you have | Read |
| ----------- | ---- |
| **2 minutes** | [`distribute.go`](services/api/internal/modules/budgeting/internal/domain/distribute.go): splits an amount over days in whole rupiah, so that the parts always add up |
| **10 minutes** | [The specification](docs/04-domain/budget-engine.md) (§3, §4 and the vectors in §7), then [`engine.go`](services/api/internal/modules/budgeting/internal/domain/engine.go) and [`engine_test.go`](services/api/internal/modules/budgeting/internal/domain/engine_test.go) |
| **TypeScript and React** | [`budget-page.tsx`](apps/web/src/features/budgeting/ui/budget-page.tsx), its hooks in [`budgets.ts`](apps/web/src/features/budgeting/api/budgets.ts), and [`session.ts`](apps/web/src/shared/api/session.ts), where concurrent requests share one token refresh |
| **Architecture** | [`rules.go`](services/api/internal/archtest/rules.go): module boundaries as a plain Go test |
| **Working with AI agents** | [`ai-workflow/`](ai-workflow/README.md): manual, reviewer agent, merge hook and its tests; and [open questions](docs/00-governance/open-questions.md) |

## Three ideas to look for

1. **The specification comes first, and CI checks it.** Expected numbers are written in
   [the specification](docs/04-domain/budget-engine.md) as golden vectors (TV-001 to TV-018, TV-C1 to
   TV-C6). [`vectors_test.go`](services/api/internal/archtest/vectors_test.go) reads that table and
   fails when a vector has no test, or when a test names a vector the specification does not have.
2. **Boundaries are tests, not agreements.** [`rules.go`](services/api/internal/archtest/rules.go)
   fails the build on a forbidden import. The engine may import only the standard library and the
   kernel, so it cannot reach a database or a clock.
3. **Agents do not guess; the owner decides.** When the documents do not answer something, it goes
   to [open questions](docs/00-governance/open-questions.md) with options and a recommendation. OQ-20
   was decided from data: 11 of 26 real entries dropped the "k".

## Run it

Go 1.26 or later. There are no external Go dependencies and no database.

```bash
cd code/services/api
go vet ./...
go test -race ./...
```

Node 24 and pnpm 11:

```bash
cd code/apps/web
pnpm install --frozen-lockfile
pnpm typecheck
pnpm test
```

The agent hook tests need only Bash and `jq`; they use a fake `gh` and no network:

```bash
bash code/ai-workflow/hooks/test-hooks.sh
```

GitHub Actions runs the same commands on every change to this folder
([workflow](../.github/workflows/code-excerpt.yml)). On 29 December 2026 the excerpt had 42 Go test
functions and 98 web test cases. These belong to the excerpt; the totals on the showcase pages
count the whole private repository.

## What is here

| Path | Contents |
| ---- | -------- |
| `services/api/internal/kernel/` | Money (integer rupiah), quantity (integer thousandths) and calendar (dates, periods, week segments) |
| `services/api/internal/modules/budgeting/internal/domain/` | The budget engine: distribution, allocation, rollover, re-balancing, payday periods |
| `services/api/internal/archtest/` | Module boundary rules and the golden-vector check |
| `apps/web/src/features/budgeting/` | The budget screen: page, query hooks, period helpers |
| `apps/web/src/shared/` | API client and session, money and quantity helpers, three UI atoms, the messages this screen uses |
| `contracts/fixtures/amounts.json` | Money cases that the Go and web tests both read |
| `docs/` | The engine specification, [ADR-0007](docs/03-architecture/adr/0007-adaptive-allocation-segments.md) and five open questions |
| `ai-workflow/` | The agent manual, one of the nine agent skills, three of the eight role agents (the reviewer, backend and tester), two hooks with their tests, and a [review log summary](ai-workflow/review-log.md). [Start here](ai-workflow/README.md) |

## What differs from the private repository

Every file not listed here is an unchanged copy.

| File | Change |
| ---- | ------ |
| `services/api/go.mod` | Reduced to the module path and Go version; the published packages use only the standard library |
| `services/api/internal/archtest/arch_test.go` | The sanity check on the number of packages is 6 instead of 10, because only 6 are published |
| `services/api/internal/archtest/vectors_test.go` | Reads only the budget engine specification. The private version also reads the entry-parser vectors (PV) |
| `services/api/internal/kernel/money/amounts_fixture_test.go` | **Added.** In the private repository a test in the ledger module, not published, reads this fixture |
| `apps/web/src/shared/lib/amounts.fixture.test.ts` | **Adapted** from the entry form's parity test; the cases that need the form are left out |
| `apps/web/src/features/budgeting/ui/budget-page.test.tsx` | **Added.** The private repository tests this screen with Playwright against the real API |
| `apps/web/src/shared/api/schema.d.ts` | Generated file, trimmed to the three budget operations this screen calls |
| `apps/web/src/shared/i18n/messages/id-ID.json` | Trimmed to the messages this screen uses |
| `apps/web/package.json`, `pnpm-lock.yaml`, `tsconfig.json` | Reduced to what type checking and the tests need |
| `docs/00-governance/open-questions.md` | 5 of 38 entries. In OQ-20 the examples taken from real messages are removed |
| `ai-workflow/AGENTS.md`, `ai-workflow/skills/financial-logic/SKILL.md` | A note was added at the top. They are `AGENTS.md` and `.agents/skills/financial-logic/SKILL.md` in the private repository, and were moved so that coding tools do not treat them as instructions for this one |
| `ai-workflow/agents/*.md` | A note was added below the front matter. They are `.agents/agents/*.md` in the private repository |
| `ai-workflow/hooks/*.sh`, `ai-workflow/settings.json` | Content unchanged, but moved from `.claude/hooks/` and `.claude/settings.json`, so they are not active in this repository |
| `ai-workflow/review-log.md` | **Summary** of the private review log, written for the excerpt |
| `README.md`, `ai-workflow/README.md`, `NOTICE.md`, `.gitignore` | Written for the excerpt |

Comments and documents mention files, requirements and pull requests that are not published.

## What stays private

The entry parser, the Telegram bot, photo and OCR entry, imports, authentication on the server,
database code and migrations, the HTTP layer, the full API contract, and the corpus of real
messages. A commercial edition is planned. I am happy to walk through any of it in an interview.
