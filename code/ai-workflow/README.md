# How AI agents work on Lumbung

[← Back to the code excerpt](../README.md) · [Engineering practices](../../docs/engineering.md)

These are the real files that steer and check AI coding agents in Lumbung's private repository.
They are published to be read. Nothing here is active in this repository.

## What to read

| File | What it is | In the private repository |
| ---- | ---------- | ------------------------- |
| [`agents/reviewer.md`](agents/reviewer.md) | A read-only agent that reviews a change it did not write, in its own context | `.agents/agents/reviewer.md` |
| [`agents/backend.md`](agents/backend.md), [`agents/tester.md`](agents/tester.md) | Two of the seven other role agents. Each is short: it names the files the role owns and the playbooks it must follow | `.agents/agents/` |
| [`hooks/merge-on-green.sh`](hooks/merge-on-green.sh) | A Claude Code hook that blocks `gh pr merge` unless every reported check passed or was skipped | `.claude/hooks/` |
| [`hooks/reviewer-readonly.sh`](hooks/reviewer-readonly.sh) | A hook that limits the reviewer's shell to read-only `git` and `gh` commands | `.claude/hooks/` |
| [`hooks/test-hooks.sh`](hooks/test-hooks.sh) | 74 offline test cases for both hooks | `.claude/hooks/` |
| [`settings.json`](settings.json) | Registers the two hooks | `.claude/settings.json` |
| [`review-log.md`](review-log.md) | Summary of the reviewer runs and hook checks so far | `docs/08-quality/ai-review-log.md` |
| [`AGENTS.md`](AGENTS.md) | The agent manual, from an earlier commit. The section on agent roles that the agent files call §10 was added later and is not in this copy | `AGENTS.md` |
| [`skills/financial-logic/SKILL.md`](skills/financial-logic/SKILL.md) | One of the nine playbooks, for anything that touches money | `.agents/skills/` |

The agents and hooks were copied from commit `ad8a10c` on 29 December 2026.
[What was changed](../README.md#what-differs-from-the-private-repository) is listed with the rest
of the excerpt. The files mention documents and playbooks that are not published.

## The intended flow

1. Role agents work in order: requirements, backend (contract first), frontend, tests. The
   Product Owner decides the open questions.
2. The `reviewer` agent reviews the pull request before merge. It reports findings with file, line,
   severity and the rule broken, and changes nothing.
3. The author checks every finding and records the run in the log, including false findings and
   runs that found nothing.
4. The merge hook refuses a merge from Claude Code while a check is failing, pending or missing.

Steps 2 to 4 have each been used at least once. Step 1 has not: see the limits.

## Limits

This setup was added on 29 December 2026, so there is little experience with it yet.
Its decision record (ADR-0038, not published) is still marked as proposed.

- **The role agents are untested in practice.** The requirements (BA), backend (BE), frontend (FE)
  and tester (QA) agents are defined and load, but have not been used on a feature.
- **Most reviews so far did not use the registered agent.** Runs 1 to 5 gave the reviewer's
  instructions to an ordinary read-only subagent. Only run 7 used the registered `reviewer`.
- **The live check is narrow.** The reviewer and both hooks were shown working in one Claude Code
  desktop session on 29 December 2026. Command-line sessions were not tested.
- **The merge hook covers only Claude Code sessions that load these settings.** It does not stop a
  merge from the GitHub website, from a terminal, by `git push` or by another tool. GitHub itself
  does not enforce green checks on the private repository.
- **The hooks guard against mistakes. They are not a security boundary.** They read the command text,
  so a merge hidden in a variable, a script or an alias is not caught.
- **Known gaps remain.** On a machine without `jq`, one known spelling of a merge command still gets
  past the hook, and some harmless commands are blocked. With `jq`, a harmless command that mentions
  both `gh` and "merge" is blocked too.
- **"Green" means the checks that ran.** The private CI runs only the workflows for the paths a
  change touches.

## Run the hook tests

You need Bash and `jq`. The tests use a fake `gh`, so they need no network and merge nothing.

```bash
bash code/ai-workflow/hooks/test-hooks.sh
```

Every bypass the reviewer found in runs 3 to 5 is now a test case. Passing tests show that the listed
inputs are handled, not that no bypass is left.
