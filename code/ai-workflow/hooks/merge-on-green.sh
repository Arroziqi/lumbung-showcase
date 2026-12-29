#!/usr/bin/env bash
# merge-on-green: Claude Code PreToolUse hook (matcher "Bash").
#
# A best-effort guard against an AI agent merging a PR whose checks are not green.
# It is not a security boundary (engineering standards §8.4 lists what it does not cover).
#
# Rule: any Bash command that mentions both `gh` and "merge" is blocked unless it is
# exactly one standalone command of the form
#     gh pr merge <number|PR URL> [--squash|--merge|--rebase|--delete-branch|-s|-m|-r|-d]
#                                  [--repo|-R owner/name]
# and every check on that PR is `pass` or `skipping`. Failing, cancelled, pending or
# missing checks block it, as does anything the hook cannot parse (fail closed). Merges
# through `gh api` (REST or GraphQL) and other spellings are therefore always blocked.
#
# Input: the hook JSON on stdin. Exit 0 allows; exit 2 blocks, reason on stderr.
set -uo pipefail

GH="${MERGE_GUARD_GH:-gh}"
input="$(cat)"

block() {
  printf 'merge-on-green: merge blocked. %s\n' "$1" >&2
  printf "Only a standalone 'gh pr merge <number>' with all checks green is allowed; leave red or pending PRs to the Product Owner.\n" >&2
  exit 2
}

if command -v jq >/dev/null 2>&1; then
  cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || cmd="$input"
else
  # No jq: the raw JSON cannot be decoded reliably, so block anything that mentions gh.
  norm="$(printf '%s' "$input" | tr -d '"\\'"'"'\n\r' | tr '[:upper:]' '[:lower:]')"
  case "$norm" in *gh*) block "jq is not installed, so a gh command cannot be checked." ;; esac
  exit 0
fi

# Detection runs on a normalised copy: quotes, backslashes and line breaks removed,
# lower case, so `GH`, `me""rge`, `mer\ge` or `g\h` are still seen. "gh" is matched as
# a substring (it also catches a path such as /opt/homebrew/bin/gh). Not merge-related:
# allow. Indirection (variables, eval, scripts, files) is not resolved; see §8.4.
norm="$(printf '%s' "$cmd" | tr -d '"\\'"'"'\n\r' | tr '[:upper:]' '[:lower:]')"
case "$norm" in *gh*) ;; *) exit 0 ;; esac
case "$norm" in *merge*) ;; *) exit 0 ;; esac

command -v jq >/dev/null 2>&1 || block "jq is not installed, so the command cannot be checked."

# Exactly one simple command: no separators, quotes, substitution, globs or newlines.
case "$cmd" in
  *[\;\&\|\<\>\`\$\(\)\{\}\'\"\\\*\?\!]*|*$'\n'*)
    block "The command must be a single 'gh pr merge' with no chaining, quotes or substitution." ;;
esac

read -r -a w <<<"$cmd"
[ "${w[0]:-}" = gh ] && [ "${w[1]:-}" = pr ] && [ "${w[2]:-}" = merge ] ||
  block "Only the form 'gh pr merge <number>' is allowed (no global flags, no gh api)."

selector=""
repo_args=()
i=3
while [ $i -lt ${#w[@]} ]; do
  t="${w[$i]}"
  case "$t" in
    --squash|--merge|--rebase|--delete-branch|-s|-m|-r|-d) ;;
    -R|--repo)
      v="${w[$((i + 1))]:-}"
      printf '%s' "$v" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' || block "Bad --repo value '$v'."
      repo_args=(--repo "$v"); i=$((i + 1)) ;;
    -*) block "Flag '$t' is not allowed here." ;;
    *)
      [ -z "$selector" ] || block "More than one PR selector ('$selector', '$t')."
      printf '%s' "$t" | grep -Eq '^([0-9]+|https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+)$' ||
        block "'$t' is not a PR number or PR URL."
      selector="$t" ;;
  esac
  i=$((i + 1))
done
[ -n "$selector" ] || block "Name the PR by number or URL; the current-branch form is not allowed."

checks="$("$GH" pr checks "$selector" ${repo_args[@]+"${repo_args[@]}"} --json name,workflow,bucket,state 2>&1)"
status=$?
if ! printf '%s' "$checks" | jq -e 'type == "array"' >/dev/null 2>&1; then
  printf '%s' "$checks" | grep -qi 'no checks reported' &&
    block "The PR has no checks reported, so it cannot be shown to be green."
  block "Could not read the PR's checks (gh exit $status): $(printf '%s' "$checks" | head -c 300)"
fi

[ "$(printf '%s' "$checks" | jq 'length')" -gt 0 ] ||
  block "The PR has no checks reported, so it cannot be shown to be green."

bad="$(printf '%s' "$checks" | jq -r '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | map((if (.workflow // "") != "" then "\(.workflow)/" else "" end) + "\(.name) (\(.bucket))") | join(", ")')"
[ -z "$bad" ] || block "Checks not green: $bad."

exit 0
