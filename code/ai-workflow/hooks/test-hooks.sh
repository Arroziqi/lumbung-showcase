#!/usr/bin/env bash
# Offline tests for merge-on-green.sh and reviewer-readonly.sh.
# A fake `gh` returns fixed check states, so nothing is merged and no network is used.
# Run: bash .claude/hooks/test-hooks.sh
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat >"$tmp/gh" <<'EOF'
#!/usr/bin/env bash
# fake gh: `gh pr checks <sel> ...` prints the fixture named by the selector.
[ "$1 $2" = "pr checks" ] || { echo "unexpected: $*" >&2; exit 9; }
case "$3" in
  101) echo '[{"name":"api/check","bucket":"pass","state":"SUCCESS"},{"name":"e2e/smoke","bucket":"skipping","state":"SKIPPED"}]' ;;
  102) echo '[{"name":"api/check","bucket":"fail","state":"FAILURE"},{"name":"web/check","bucket":"pass","state":"SUCCESS"}]'; exit 1 ;;
  103) echo '[{"name":"api/check","bucket":"pending","state":"IN_PROGRESS"}]'; exit 8 ;;
  104) echo 'no checks reported on the '"'"'x'"'"' branch' >&2; exit 1 ;;
  105) echo '[{"name":"e2e/smoke","bucket":"cancel","state":"CANCELLED"}]'; exit 1 ;;
  https://github.com/o/r/pull/101) echo '[{"name":"api/check","bucket":"pass","state":"SUCCESS"}]' ;;
  *) echo "no pull requests found for branch \"$3\"" >&2; exit 1 ;;
esac
EOF
chmod +x "$tmp/gh"
export MERGE_GUARD_GH="$tmp/gh"

fail=0
run() { # name expected-exit hook json
  local name="$1" want="$2" hook="$3" json="$4" got
  printf '%s' "$json" | "$here/$hook" >/dev/null 2>"$tmp/err"; got=$?
  if [ "$got" = "$want" ]; then echo "ok   $name"; else echo "FAIL $name: want $want got $got: $(cat "$tmp/err")"; fail=1; fi
}
bash_call() { jq -cn --arg c "$1" --arg a "${2:-}" '{tool_name:"Bash",tool_input:{command:$c}} + (if $a == "" then {} else {agent_type:$a} end)'; }

# merge-on-green
run "non-merge command passes"         0 merge-on-green.sh "$(bash_call 'gh pr view 101')"
run "green PR may merge"               0 merge-on-green.sh "$(bash_call 'gh pr merge 101 --squash')"
run "current-branch form blocks"       2 merge-on-green.sh "$(bash_call 'gh pr merge --squash --delete-branch')"
run "failing check blocks"             2 merge-on-green.sh "$(bash_call 'gh pr merge 102 --squash')"
run "pending check blocks"             2 merge-on-green.sh "$(bash_call 'gh pr merge 103 --merge')"
run "no checks blocks"                 2 merge-on-green.sh "$(bash_call 'gh pr merge 104')"
run "cancelled check blocks"           2 merge-on-green.sh "$(bash_call 'gh pr merge 105')"
run "chained merge blocks"             2 merge-on-green.sh "$(bash_call 'cd /x && gh pr merge 102 --squash && echo done')"
run "--admin does not bypass"          2 merge-on-green.sh "$(bash_call 'gh pr merge 103 --admin')"
run "--auto does not bypass"           2 merge-on-green.sh "$(bash_call 'gh pr merge 103 --auto --squash')"
run "repo flag passes through"         2 merge-on-green.sh "$(bash_call 'gh pr merge 102 -R o/r --squash')"
run "subject flag blocks"              2 merge-on-green.sh "$(bash_call 'gh pr merge 101 -t title --squash')"
run "PR URL may merge"                 0 merge-on-green.sh "$(bash_call 'gh pr merge https://github.com/o/r/pull/101 --squash -d')"
# Bypasses found by the reviewer on PR #65 (review log run 3), now blocked:
run "second merge in chain blocks"     2 merge-on-green.sh "$(bash_call 'gh pr merge 102; gh pr merge 101')"
run "checkout then merge blocks"       2 merge-on-green.sh "$(bash_call 'git checkout red && gh pr merge')"
run "global -R before pr blocks"       2 merge-on-green.sh "$(bash_call 'gh -R o/r pr merge 102')"
run "-R between pr and merge blocks"   2 merge-on-green.sh "$(bash_call 'gh pr -R o/r merge 102')"
run "quoted body with number blocks"   2 merge-on-green.sh "$(bash_call 'gh pr merge -b "x 101 y" 102')"
run "combined flags block"             2 merge-on-green.sh "$(bash_call 'gh pr merge -sb 101 102')"
run "two selectors block"              2 merge-on-green.sh "$(bash_call 'gh pr merge 101 102')"
run "attached -R value blocks"         2 merge-on-green.sh "$(bash_call 'gh pr merge -Ro/r 101')"
run "graphql merge blocks"             2 merge-on-green.sh "$(bash_call 'gh api graphql -f query=mutation{mergePullRequest}')"
run "REST merges endpoint blocks"      2 merge-on-green.sh "$(bash_call 'gh api -X POST repos/o/r/merges')"
run "variable PR in API path blocks"   2 merge-on-green.sh "$(bash_call 'gh api -X PUT repos/o/r/pulls/$N/merge')"
# Bypasses found by the reviewer's re-run on cacb7ea (review log run 4), now blocked:
run "uppercase GH blocks"              2 merge-on-green.sh "$(bash_call 'GH pr merge 102')"
run "mixed-case Gh --admin blocks"     2 merge-on-green.sh "$(bash_call 'Gh pr merge 102 --admin')"
run "full path to GH blocks"           2 merge-on-green.sh "$(bash_call '/opt/homebrew/bin/GH pr merge 102')"
run "empty quotes in merge block"      2 merge-on-green.sh "$(bash_call 'gh pr me""rge 102')"
run "single quotes in merge block"     2 merge-on-green.sh "$(bash_call "gh pr mer'g'e 102")"
run "backslash in merge blocks"        2 merge-on-green.sh "$(bash_call 'gh pr mer\ge 102')"
run "backslash-newline blocks"         2 merge-on-green.sh "$(bash_call $'gh pr mer\\\nge 102')"
run "quoted gh blocks"                 2 merge-on-green.sh "$(bash_call 'g""h pr merge 102')"
run "backslash in gh blocks"           2 merge-on-green.sh "$(bash_call 'g\h pr merge 102')"
run "git merge without gh passes"      0 merge-on-green.sh "$(bash_call 'git merge-base HEAD origin/mvp3')"
run "raw API merge blocks"             2 merge-on-green.sh "$(bash_call 'gh api -X PUT repos/o/r/pulls/101/merge')"
run "unknown PR blocks"                2 merge-on-green.sh "$(bash_call 'gh pr merge no-such-branch')"

# reviewer-readonly
run "main session untouched"           0 reviewer-readonly.sh "$(bash_call 'git commit -m x')"
run "other agent untouched"            0 reviewer-readonly.sh "$(bash_call 'rm -rf x' backend)"
run "reviewer: gh pr diff"             0 reviewer-readonly.sh "$(bash_call 'gh pr diff 58' reviewer)"
run "reviewer: git diff range"         0 reviewer-readonly.sh "$(bash_call 'git diff origin/mvp3...HEAD -- docs' reviewer)"
run "reviewer: gh pr checks"           0 reviewer-readonly.sh "$(bash_call 'gh pr checks 58' reviewer)"
run "reviewer: commit blocked"         2 reviewer-readonly.sh "$(bash_call 'git commit -am x' reviewer)"
run "reviewer: push blocked"           2 reviewer-readonly.sh "$(bash_call 'git push origin HEAD' reviewer)"
run "reviewer: comment blocked"        2 reviewer-readonly.sh "$(bash_call 'gh pr comment 58 -b hi' reviewer)"
run "reviewer: review blocked"         2 reviewer-readonly.sh "$(bash_call 'gh pr review 58 --approve' reviewer)"
run "reviewer: merge blocked"          2 reviewer-readonly.sh "$(bash_call 'gh pr merge 58' reviewer)"
run "reviewer: redirect blocked"       2 reviewer-readonly.sh "$(bash_call 'git diff > a.patch' reviewer)"
run "reviewer: chain blocked"          2 reviewer-readonly.sh "$(bash_call 'git log; rm x' reviewer)"
run "reviewer: --output blocked"       2 reviewer-readonly.sh "$(bash_call 'git diff --output=x' reviewer)"
run "reviewer: git -c blocked"         2 reviewer-readonly.sh "$(bash_call 'git -c core.pager=sh log' reviewer)"
run "reviewer: grep -O blocked"        2 reviewer-readonly.sh "$(bash_call 'git grep -O foo' reviewer)"
run "reviewer: gh api blocked"         2 reviewer-readonly.sh "$(bash_call 'gh api -X POST repos/o/r/issues/58/comments' reviewer)"
run "reviewer: sed -i blocked"         2 reviewer-readonly.sh "$(bash_call 'sed -i s/a/b/ f' reviewer)"
run "reviewer: git show sha:path"      0 reviewer-readonly.sh "$(bash_call 'git show e780d19:apps/web/a.tsx' reviewer)"
run "reviewer: gh pr view --json"      0 reviewer-readonly.sh "$(bash_call 'gh pr view 58 --json files,headRefOid' reviewer)"
run "reviewer: git log -n5 --oneline"  0 reviewer-readonly.sh "$(bash_call 'git log -n5 --oneline origin/mvp3' reviewer)"
# Bypasses found by the reviewer on PR #65 (review log run 3), now blocked:
run "reviewer: grep -Ocmd blocked"     2 reviewer-readonly.sh "$(bash_call 'git grep -Orm foo' reviewer)"
run "reviewer: quoted -O blocked"      2 reviewer-readonly.sh "$(bash_call 'git grep "-O" foo' reviewer)"
run "reviewer: abbreviated opt blocked" 2 reviewer-readonly.sh "$(bash_call 'git log --outp=x' reviewer)"
run "reviewer: difftool blocked"       2 reviewer-readonly.sh "$(bash_call 'git difftool -y -x rm HEAD~1' reviewer)"
run "reviewer: branch -D blocked"      2 reviewer-readonly.sh "$(bash_call 'git branch -r -D origin/mvp3' reviewer)"
run "reviewer: ls blocked"             2 reviewer-readonly.sh "$(bash_call 'ls -la' reviewer)"
run "reviewer: gh run view -w blocked" 2 reviewer-readonly.sh "$(bash_call 'gh run view 1 -w' reviewer)"
run "reviewer: gh run list -w ok"      0 reviewer-readonly.sh "$(bash_call 'gh run list -w api' reviewer)"
run "reviewer: git diff --no-index"    2 reviewer-readonly.sh "$(bash_call 'git diff --no-index a b' reviewer)"

# Without jq both hooks fail closed for the calls they guard.
nojq="$tmp/nojq"; mkdir "$nojq"
for b in bash cat grep head tr; do ln -s "$(command -v "$b")" "$nojq/$b"; done
nojq_run() { # name expected-exit hook raw-json
  local got; printf '%s' "$4" | PATH="$nojq" "$nojq/bash" "$here/$3" >/dev/null 2>&1; got=$?
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: want $2 got $got"; fail=1; fi
}
nojq_run "no jq: merge blocks"           2 merge-on-green.sh '{"tool_input":{"command":"gh pr merge 101"}}'
nojq_run "no jq: escaped newline blocks"  2 merge-on-green.sh '{"tool_input":{"command":"true\ngh pr merge 102"}}'
nojq_run "no jq: backslash-newline blocks" 2 merge-on-green.sh '{"tool_input":{"command":"gh pr mer\\\nge 102"}}'
nojq_run "no jq: any gh command blocks"  2 merge-on-green.sh '{"tool_input":{"command":"gh pr view 1"}}'
nojq_run "no jq: other command passes"   0 merge-on-green.sh '{"tool_input":{"command":"ls"}}'
nojq_run "no jq: reviewer blocked"       2 reviewer-readonly.sh '{"agent_type":"reviewer","tool_input":{"command":"git status"}}'
nojq_run "no jq: main session passes"    0 reviewer-readonly.sh '{"tool_input":{"command":"git push"}}'
run "reviewer: bad JSON blocked"       2 reviewer-readonly.sh '{"agent_type":"reviewer", broken'
run "bad JSON, not reviewer passes"    0 reviewer-readonly.sh '{"tool_input": broken'


exit $fail
