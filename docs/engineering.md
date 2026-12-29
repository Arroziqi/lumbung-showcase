# Engineering process: spec-first, traceable, verified

[← Back to the README](../README.md) · [Delivery](delivery.md) · [Quality](quality.md) · [Decisions](decisions.md)

The project started with documents, not code, and the documents still lead it. A short
**constitution** sets the non-negotiable rules; everything below it can be traced up to it.

## The source-of-truth hierarchy

When two artefacts disagree, the higher one wins and the lower one is fixed. A higher one
that is itself wrong is amended first (an ADR, a requirement change, or a constitutional
amendment), never silently ignored.

```mermaid
flowchart TB
  C["1. Constitution<br/>mission, principles, money and data rules"] --> A["2. Accepted ADRs<br/>37 decisions"]
  A --> P["3. PRD per MVP<br/>goals, scope, numbered decisions"]
  P --> S["4. SRS + user stories<br/>195 requirements, 39 business rules,<br/>51 stories, 255 acceptance criteria"]
  S --> D["5. Domain specifications<br/>domain model, budget engine with golden vectors"]
  D --> K["6. Contracts<br/>OpenAPI 3.1 (59 operations), database schema"]
  K --> G["7. Guides<br/>architecture, UX spec, standards, test strategy"]
  G --> X["8. Code and tests"]
```

## Traceability: from a product goal to a passing test

Every requirement has a stable ID that is never reused. IDs flow downward, and tests name the
IDs they prove, so a requirement can be followed from the PRD to the test that checks it.

```mermaid
flowchart LR
  PRD["PRD<br/><b>FR-16</b> recording by chat<br/><b>NFR-13</b> idempotency"] --> SRS["SRS<br/><b>SRS-CHT-009</b><br/>an update is processed<br/>at most once<br/><b>BR-024</b> idempotency"]
  SRS --> US["User story<br/><b>US-028</b><br/>record by chat<br/><b>AC-028-1…9</b>"]
  US --> ADR["ADR<br/><b>ADR-0025, 0026</b><br/>update log, outbox,<br/>commit then acknowledge"]
  ADR --> CT["Contract and schema<br/>capture.telegram_updates<br/>update_id unique"]
  CT --> CODE["Code<br/>capture HandleUpdate,<br/>Telegram poller"]
  CODE --> T1["Integration test<br/>redelivery and restart<br/>give no second reply"]
  CODE --> T2["Playwright <b>E2E-14</b><br/>message → recorded →<br/>on the dashboard → Batalkan"]
```

A second example, money:

```mermaid
flowchart LR
  P2["Constitution <b>D1</b><br/>money is integer IDR"] --> B2["<b>BR-002</b><br/>item and total amounts,<br/>half-up rounding"]
  B2 --> A2["<b>ADR-0004</b><br/>BIGINT, int64,<br/>quantities as strings"]
  A2 --> F2["Shared fixture<br/>amounts.json"]
  F2 --> G2["Go test<br/>ItemAmounts, BuildItems"]
  F2 --> W2["Web test<br/>computeItem, form preview"]
```

Before a release is called done, a **release readiness** document lists every `Must`
requirement next to the test that proves it. The MVP 2 audit traced 68 `Must` and 3 `Should`
requirements, found one rule that was specified but never implemented, and added it with tests.

## How one change is made

```mermaid
flowchart TD
  Q["Need or question"] --> OQ{"Do the documents<br/>answer it?"}
  OQ -->|"no"| REC["Write an open question<br/>with options and a recommendation"]
  REC --> PO["Product owner decides"]
  PO --> DOC
  OQ -->|"yes"| DOC["Update the documents first<br/>SRS, ADR, contract, schema"]
  DOC --> TST["Write the tests from the spec<br/>golden vectors, acceptance criteria"]
  TST --> IMPL["Implement"]
  IMPL --> PR["One pull request:<br/>docs + contract + code + tests"]
  PR --> CI{"CI green?<br/>lint, tests, coverage,<br/>contract, E2E, a11y"}
  CI -->|"no"| IMPL
  CI -->|"yes"| DOD{"Definition of done:<br/>docs, contract, tests<br/>and code agree"}
  DOD -->|"yes"| MERGE["Merge"]
  MERGE --> LOG["Progress note in the delivery plan:<br/>what was done, what was not,<br/>what was not verified"]
```

## Written rules that keep the code consistent

| Area | Rule |
| ---- | ---- |
| Names | One concept has one name across the docs, API, database, backend module and frontend feature (a glossary keeps them). |
| Normative language | Requirements use RFC 2119 words (MUST, SHOULD, MAY) and tables over prose, so a new engineer reaches the same conclusion. |
| Documents | Every document has front matter (`id`, `status`, `version`, `last_updated`); accepted documents change through review, with a version bump. |
| New technology | Needs an ADR and a row in the tech radar. "We might need it later" is not a reason. |
| Dependencies | Standard library first: the Telegram client and the XLSX reader are hand-written for that reason. |
| Honest reporting | Each progress note says what was done, what was not done, and what was not verified. |
| Working with AI coding agents | The repository has an agent manual and the constitution has a section for AI agents: read the rules first, stay in scope, never invent requirements, keep docs and code consistent in the same change, and report plainly. Published: [the manual](../code/ai-workflow/AGENTS.md), [one skill](../code/ai-workflow/skills/financial-logic/SKILL.md) and [five open questions](../code/docs/00-governance/open-questions.md) where the owner decided or an agent recommended. |
| Independent AI review | Since 29 December 2026 a [read-only reviewer agent](../code/ai-workflow/agents/reviewer.md) must review each pull request into a main line before merge, and a [hook](../code/ai-workflow/hooks/merge-on-green.sh) stops Claude Code from merging while checks are not green. Both are new and have [known limits](../code/ai-workflow/README.md#limits); the [review log summary](../code/ai-workflow/review-log.md) shows what happened so far. |

## Design as code

A token-based design system (colour primitives, semantic roles for light and dark themes,
typography, spacing, radius, motion) is the only place visual values are defined. The tokens
generate the web app's CSS variables, and CI fails if the generated files are stale. Every
screen was designed and reviewed, with its empty, loading and error states, in a
dependency-free clickable prototype before it was built. That prototype is the
[live demo](https://arroziqi.github.io/lumbung-showcase/).

```mermaid
flowchart LR
  TK["tokens.json<br/>single source of values"] --> CSS1["web app<br/>tokens.css (generated)"]
  TK --> CSS2["prototype<br/>tokens.css (generated)"]
  TK --> SG["style guide page"]
  PROTO["Clickable prototype<br/>every screen and state,<br/>both themes and roles"] --> REV["Product owner review"]
  REV --> UX["UX specification accepted"]
  UX --> APP["Next.js implementation"]
  CSS1 --> APP
```
