---
id: GOV-OPEN-QUESTIONS
title: Open Questions
status: Accepted
version: 1.13.0
owner: Product Owner
last_updated: 2026-12-06
---

# Open Questions

Questions the documents do not answer yet. Agents MUST NOT resolve these by guessing
in code. Each has a recommendation; the Product Owner decides. Blocking = must be
resolved before the named phase. Resolved questions stay here as a record.

> **Excerpt.** Five of the 38 entries of the private file, chosen because they concern the budget
> engine or show a decision made from data (OQ-20). The only edit inside an entry is marked in OQ-20.

## Summary

| ID | Question | Status | Decision |
| -- | -------- | ------ | -------- |
| OQ-08 | Current target reacts to current spending? | Resolved 2026-11-25 | No (snapshot); UI shows remaining target |
| OQ-12 | TV-011 "4 rollover revision batches" vs §4 "same value → no revision" | Resolved 2026-11-30 | Keep §4: revisions only for changed targets; TV-011 = 4 rollovers, 3 revision batches |
| OQ-13 | Status of a week that spans two months | Resolved 2026-12-01 | BR-005 applied to the whole week: the week containing today is `current` |
| OQ-20 | Bare numbers below 1 000 in entry text (`teh 10`) | Resolved 2026-12-03 | (b) read as thousands with a note; decided from the corpus (11 of 26 cases drop the `k`) |
| OQ-30 | Future budgets when the start day changes | Open (recommendation implemented in M12.3) | (a) keep the amount, spread it over the new dates; a budget whose start is no longer a period start is hidden |

## Details

### OQ-08 — Should the current week's target react to the current week's spending?
- Raised: 2026-11-24 · Blocking: No · Affects: BR-007, BR-008
- **Resolution (2026-11-25): no.** The current target is a snapshot taken at week
  start; the UI shows "sisa target" (target − actual), which updates in real time.

### OQ-12 — How many revisions does TV-011 expect?
- Raised: 2026-11-30 · Blocking: No (M3 persistence PR) · Affects: budget engine §4 and §7
  TV-011, SRS-BUD-008
- Finding: budget engine §4 says a revision row is appended only for a segment whose
  target changed ("same value → no revision"). TV-011 expects "4 rollover revision
  batches". When W1 of Feb 2027 becomes current, the rollover distributes 2.000.000 over
  the same four weeks again: every target stays 500.000, so §4 writes no revision. Only
  the rollovers into W2, W3 and W4 change targets: 3 batches.
- Options: (a) keep §4 as written; TV-011 means 4 rollovers, of which the first changes
  nothing (3 revision batches); (b) write a `week_rollover` revision for every segment a
  rollover touches, even with the same value (4 batches, more history rows).
- Recommendation: (a). History then only shows real changes, and the domain tests
  already follow §4. If accepted, TV-011's wording becomes "4 rollovers, 3 revision
  batches (the first changes nothing)".
- **Resolution (2026-11-30, Product Owner): (a).** TV-011 reworded in the budget engine
  spec (1.0.1).

### OQ-13 — Status of a week that spans two months
- Raised: 2026-12-01 · Blocking: No (before M4.2, weekly report) · Affects: budget engine
  §5, contract `Week.status`, SRS-RPT-002, S-11
- Finding: budget engine §5 says a week's `status` is "the status of the latest segment of
  the week". For the week 30 Nov – 6 Dec 2026 on Monday 30 Nov, the latest segment
  (1–6 Dec) has not started, so the week the household is living in reads `planned`
  ("Akan datang"), while its first segment (30 Nov) is `current`. From 1 Dec on, both
  readings agree. Weeks inside one month are not affected.
- Options: (a) keep §5: the last segment's status; (b) apply BR-005 to the whole week:
  `closed` if `week_end < today`, `current` if it contains today, `planned` if
  `week_start > today`.
- Recommendation: (b). The week containing today is always "Berjalan", which is what the
  overview week card and the weekly report table mean. If accepted, budget engine §5 and
  the contract's `Week` description change, with a reporting domain test for the split week.
- **Resolution (2026-12-01, Product Owner): (b).** Budget engine §5 (1.0.2) and the
  contract's `Week` description reworded; reporting's `WeekView` applies BR-005 to the
  whole week, with a domain test for the split week (M4.1, PR #20).

### OQ-20 — Bare numbers below 1 000 in entry text
- Raised: 2026-12-02 (SRS MVP 2, BR-014) · Blocking: parser implementation · Affects:
  BR-014, PV-013, chat friction (P1)
- Context: in notes people often drop the `k`: `teh 10` usually means Rp10.000, but it
  could be Rp10 (rare) or a quantity. The SRS draft marks it `ambiguous_amount`
  (blocking), so the bot asks every time.
- Options:
  - (a) Always ask (current draft). Safe, but slow if the household writes this way often.
  - (b) Read a bare number below 1 000 as thousands (`10` → Rp10.000) with a note
    "dibaca Rp10.000"; Batalkan or a correction fixes the rare wrong case.
  - (c) (a) by default, with a per-household setting to switch to (b).
- Recommendation: (b) if the real-message corpus shows the household drops `k` often,
  else (a). Decide once the corpus is collected (first step of MVP 2 delivery); until
  then the SRS keeps (a).
- **Resolution (2026-12-03, Product Owner): (b).** In the first corpus (M7.0) every
  number below 1 000 written without `k` meant thousands (11 of 26 cases; examples from
  real messages removed for this excerpt). SRS MVP 2 BR-014, PV-013, PRD MVP 2 D2-13.

### OQ-30 — Future budgets when the start day changes
- Raised: 2026-12-06 (M12.3) · Blocking: no (the recommendation is implemented and easy to
  change) · Affects: BR-033, budgeting `ChangeStartDay`, database schema §6
- Context: the owner may set budgets up to 12 months ahead (SRS-BUD-002). A start-day
  change can move the dates of a future period that already has a budget (Januari 2027
  budget Rp3.000.000, then start day 1 → 25 makes 1–24 Jan a transition period), or make
  its start date no period start at all (a 25 Jan budget, then the change is cancelled).
  BR-033 and SRS-PER-004 protect only periods that began.
- Options: (a) keep the amount and spread it over the new dates (nothing in it started,
  like a budget change); a budget whose start is no longer a period start is kept but not
  shown; the owner sees the transition notice with the suggested amount and can adjust;
  (b) refuse the change while such a budget exists; (c) delete those future budgets.
- Recommendation: (a). (b) blocks AC-040-5 (change back after budgeting the transition
  period) with no way out, since budgets cannot be deleted; (c) loses the owner's input.
  (a) keeps every row: refitted allocations are marked `superseded_at`, their revisions
  stay (database schema §6).
