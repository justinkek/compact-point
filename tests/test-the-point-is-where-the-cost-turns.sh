#!/usr/bin/env bash

built="${COMPACT_POINT_BUILT:?run this through tests/run-tests}"
hook="$built/claude/hooks/say-the-compact-point.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

export COMPACT_POINT_HOME="$work/home"
mkdir -p "$COMPACT_POINT_HOME"

pass=0
fail=0

assert() {
  if [ "$2" = "0" ]; then
    printf '  PASS  %s\n' "$1"
    pass=$((pass + 1))
  else
    printf '  FAIL  %s - %s\n' "$1" "$3"
    fail=$((fail + 1))
  fi
}

# A transcript the hook can read: one line per turn, holding the context that
# turn was charged for.
transcript() {
  local file="$1"
  shift
  : > "$file"
  for size in "$@"; do
    printf '{"message":{"usage":{"input_tokens":10,"cache_read_input_tokens":%d}}}\n' \
      "$((size - 10))" >> "$file"
  done
}

turns() {
  local base="$1" growth="$2" count="$3" i=0
  while [ "$i" -lt "$count" ]; do
    printf '%d ' "$((base + growth * i))"
    i=$((i + 1))
  done
}

said() {
  local session="$1" file="$2"
  printf '{"session_id":"%s","hook_event_name":"UserPromptSubmit","transcript_path":"%s"}' \
    "$session" "$file" | bash "$hook"
}

printf 'Test group: the point is said once the context passes it\n'

# 30k after the last compaction, growing 5k a turn: the formula puts the point
# at 30 + sqrt(2 * 5 * 430), which is 96k.
transcript "$work/past.jsonl" $(turns 30000 5000 15)
answer="$(said past "$work/past.jsonl")"

printf '%s' "$answer" | grep --quiet --fixed-strings 'best point 96k'
assert "it names the point the formula gives" "$?" "it said: $answer"

printf '%s' "$answer" | grep --quiet --fixed-strings '[compact] 100k'
assert "and the context it is at now" "$?" "it said: $answer"

printf '%s' "$answer" | grep --quiet --fixed-strings '+5.0k a turn'
assert "and the growth it measured" "$?" "it said: $answer"

printf '\nTest group: it says nothing it has already said\n'

again="$(said past "$work/past.jsonl")"
[ -z "$again" ]
assert "a second prompt in that session is silent" "$?" "it said it twice: $again"

other="$(said elsewhere "$work/past.jsonl")"
[ -n "$other" ]
assert "and another session is told once of its own" "$?" "a new session heard nothing"

printf '\nTest group: it holds its tongue where the advice would be wrong\n'

transcript "$work/early.jsonl" $(turns 30000 5000 9)
early="$(said early "$work/early.jsonl")"
[ -z "$early" ]
assert "a context of 70k, short of the point, hears nothing" "$?" "it said: $early"

transcript "$work/few.jsonl" $(turns 30000 5000 3)
few="$(said few "$work/few.jsonl")"
[ -z "$few" ]
assert "three turns is too few to average a growth from" "$?" "it said: $few"

transcript "$work/flat.jsonl" $(turns 30000 0 15)
flat="$(said flat "$work/flat.jsonl")"
[ -z "$flat" ]
assert "a context that does not grow never reaches a point" "$?" "it said: $flat"

missing="$(said missing "$work/no-such-file.jsonl")"
[ -z "$missing" ]
assert "a transcript that is not there is not read" "$?" "it said: $missing"

printf '\nTest group: the base is the context after the last compaction\n'

# Two large turns, then a fall to 30k and the same climb: the point has to come
# out where it did without them, or the fall was read as growth.
transcript "$work/compacted.jsonl" 120000 140000 $(turns 30000 5000 15)
compacted="$(said compacted "$work/compacted.jsonl")"

printf '%s' "$compacted" | grep --quiet --fixed-strings 'best point 96k'
assert "the turns before the fall are left out" "$?" "it said: $compacted"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
