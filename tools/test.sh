#!/usr/bin/env bash
# Run part of the headless test suite. CI runs the whole thing.
#   tools/test.sh                      list groups and suites
#   tools/test.sh ui marks             run whole groups
#   tools/test.sh test_jobs            run one suite (in every group that has it)
#   tools/test.sh galaxy.test_strategy run one suite from one group
#   tools/test.sh all                  the full suite (slow, ~20 min; four parts side by side ~8)
#   tools/test.sh --part=2/4            one of four even parts of the full suite (as CI does)
# Add --timings anywhere to print each suite's time.
set -euo pipefail
cd "$(dirname "$0")/../godot"
args=() groups=() only=()
for a in "$@"; do
  case "$a" in
    --*) args+=("$a") ;;
    all) ;;
    test_*|*.test_*) only+=("$a") ;;
    *) groups+=("$a") ;;
  esac
done
if [ $# -eq 0 ]; then args+=(--list); fi
[ ${#groups[@]} -gt 0 ] && args+=("--group=$(IFS=,; echo "${groups[*]}")")
[ ${#only[@]} -gt 0 ] && args+=("--only=$(IFS=,; echo "${only[*]}")")
exec godot --headless --path . -- --smoke "${args[@]}"
