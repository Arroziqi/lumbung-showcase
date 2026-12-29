# AI review log (summary)

[← How AI agents work on Lumbung](README.md)

> **Published excerpt.** This is a summary written for this repository, not a copy of the private log.
> The findings of runs 1 and 2 are left out because they describe product code that is not published.

Runs 3 to 7 reviewed the pull request that added the reviewer and the hooks. All entries are from
29 December 2026, and every run that took place used a Sonnet model.

| Run | Reviewed | Who reviewed | Blocker / Major / Minor | What happened next |
| --- | -------- | ------------ | ----------------------- | ------------------ |
| 1–2 | Two product pull requests, one of them already merged | Reviewer instructions in an ordinary read-only subagent | Not published | Passed to the Product Owner |
| 3 | The agents and hooks, first version | Same as runs 1–2 | 5 / 5 / 2, all confirmed | All fixed. 14 ways around the hooks were reproduced and became test cases; both hooks were rewritten as strict allowlists |
| 4 | The fixes from run 3 | Same as runs 1–2 | 0 / 4 / 2, all confirmed | Fixed. More bypasses, such as an uppercase `GH` or quotes inside `merge`, became test cases |
| 5 | The fixes from run 4 | Same as runs 1–2 | 0 / 0 / 1, confirmed | Fixed: without `jq`, any command that mentions `gh` was meant to be blocked |
| 6 | The fix from run 5 | Registered `reviewer` agent | Not run | The agent did not load in that session |
| 7 | The fix from run 5, **after** it was merged | Registered `reviewer` agent | 0 / 0 / 3, all confirmed | Not fixed yet. One is a remaining gap without `jq` |

Two things did not go as the rules say:

- The last fix was merged before it had a review. Run 7 reviewed it afterwards.
- Runs 1 to 5 did not use the registered agent or its read-only hook, because the session that ran
  them had started before those files existed.

## Hook checks

| Check | Result |
| ----- | ------ |
| Offline tests | 31 of 31 passed at first, yet run 3 still found 14 bypasses. After the fixes from runs 3 to 5: 74 of 74 |
| Real check states, by passing a call to the script (nothing merged) | A green pull request was allowed. One with a failing check and one with a pending check were blocked |
| First live attempts in Claude Code | **Failed.** The hook did not fire. Desktop worktree sessions load settings, hooks and agents from the main checkout, which did not have the files yet |
| Live, in a new desktop session after the main checkout was updated | **Passed for both hooks.** A merge command for a pull request with a failing check was blocked (it was already merged, so nothing was at risk), and a command outside the allowlist was blocked inside the reviewer |

Not tested: a command-line session, a worktree whose files differ from the main checkout, and a live
session without `jq`.
