#!/usr/bin/env bash
# reviewer-readonly: Claude Code PreToolUse hook (matcher "Bash").
#
# Applies only inside the `reviewer` subagent (hook input `agent_type == "reviewer"`);
# other calls pass untouched. Inside the reviewer it allows one simple command from a
# fixed allowlist of read-only git/gh subcommands, where every flag must also be on an
# allowlist. Everything else is blocked. This is a best-effort guard against mistakes,
# not a security boundary; engineering standards §8.3 lists what it does not guarantee.
#
# Input: the hook JSON on stdin. Exit 0 allows; exit 2 blocks, reason on stderr.
set -uo pipefail

input="$(cat)"

deny() {
  printf 'reviewer-readonly: blocked "%s". %s\n' "${cmd:-?}" "$1" >&2
  printf 'Allowed: git diff|log|show|status|blame|rev-parse|merge-base|ls-files|ls-tree|cat-file and gh pr view|diff|checks|list, gh run view|list, with listed read-only flags only.\n' >&2
  exit 2
}

looks_like_reviewer() { printf '%s' "$input" | grep -q '"agent_type"[[:space:]]*:[[:space:]]*"reviewer"'; }

# Without jq, or with input jq cannot parse, block if the call might be the reviewer's.
if ! command -v jq >/dev/null 2>&1; then
  looks_like_reviewer && deny "jq is not installed."
  exit 0
fi
if ! agent="$(printf '%s' "$input" | jq -er '.agent_type // ""' 2>/dev/null)"; then
  looks_like_reviewer && deny "The hook input could not be parsed."
  exit 0
fi
[ "$agent" = "reviewer" ] || exit 0
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty')"

case "$cmd" in
  *[\;\&\|\<\>\`\$\(\)\{\}\'\"\\\*\?\!\#]*|*$'\n'*)
    deny "One simple command only: no chaining, pipes, redirection, quotes, globs or substitution." ;;
esac

read -r -a w <<<"$cmd"
[ ${#w[@]} -ge 2 ] || deny "Not an allowed command."

# Positional arguments: refs, ranges, paths, PR numbers, PR URLs.
pos='^[A-Za-z0-9_./~^:@+,=%-]+$'

case "${w[0]} ${w[1]}" in
  "git diff"|"git log"|"git show"|"git status"|"git blame"|"git rev-parse"|"git merge-base"|"git ls-files"|"git ls-tree"|"git cat-file")
    flags='^(--|--stat|--name-only|--name-status|--numstat|--shortstat|--summary|--oneline|--short|--porcelain|--no-color|--first-parent|--no-merges|--cached|--staged|--abbrev-ref|--show-toplevel|--is-ancestor|-p|--patch|-s|-t|-e|-r|-w|-b|-U[0-9]+|-n|-n[0-9]+|-[0-9]+|--max-count=[0-9]+|--format=[A-Za-z0-9%:,._-]+|--pretty=[A-Za-z0-9%:,._-]+|--since=[A-Za-z0-9:._-]+|--until=[A-Za-z0-9:._-]+|-L[0-9]+,[0-9]+)$'
    start=2 ;;
  "gh pr")
    case "${w[2]:-}" in view|diff|checks|list) ;; *) deny "gh pr ${w[2]:-} is not allowed." ;; esac
    flags='^(--name-only|--patch|--comments|--json|--repo|-R|--state|--base|--head|--limit|-L|--color)$'
    start=3 ;;
  "gh run")
    case "${w[2]:-}" in
      view) flags='^(--log|--log-failed|--json|--repo|-R)$' ;;
      list) flags='^(--json|--repo|-R|--branch|-b|--limit|-L|--workflow|-w)$' ;;
      *) deny "gh run ${w[2]:-} is not allowed." ;;
    esac
    start=3 ;;
  *) deny "Not an allowed command." ;;
esac

i=$start
while [ $i -lt ${#w[@]} ]; do
  t="${w[$i]}"
  if [ "${t#-}" != "$t" ] && [ "$t" != "-" ]; then
    printf '%s' "$t" | grep -Eq "$flags" || deny "Flag '$t' is not on the read-only list."
  else
    printf '%s' "$t" | grep -Eq "$pos" || deny "Argument '$t' is not allowed."
  fi
  i=$((i + 1))
done

exit 0
