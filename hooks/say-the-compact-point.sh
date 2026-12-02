#!/usr/bin/env bash

# The cheapest moment to compact, worked out from the sizes the transcript
# already records. It says so once and never compacts anything itself.
payload="$(cat)"

. "$(dirname "$0")/lib/payload.sh"
. "$(dirname "$0")/lib/state.sh"
. "$(dirname "$0")/lib/say.sh"

event="$(hook_event_of "$payload")"

# Every number comes out of the transcript, so a machine without jq has
# nothing to read it with and the hook has nothing to say.
command -v jq >/dev/null 2>&1 || { hook_say "$event" < /dev/null; exit 0; }

transcript="$(hook_field "$payload" transcript_path || true)"
[ -n "$transcript" ] && [ -f "$transcript" ] || { hook_say "$event" < /dev/null; exit 0; }

# One line per turn: the context that turn was charged for, in tokens. A turn
# the transcript records no usage for is not a turn that read a context.
sizes="$(jq --raw-output '
  select(.message.usage != null)
  | .message.usage
  | ((.input_tokens // 0) + (.cache_read_input_tokens // 0) + (.cache_creation_input_tokens // 0))
  | select(. > 0)
' "$transcript" 2>/dev/null)"

[ -n "$sizes" ] || { hook_say "$event" < /dev/null; exit 0; }

# A compaction leaves the next turn reading less than the one before it, so the
# last fall in size is where the context the session is now growing began.
# Fewer than five turns since then is too few to average a growth from, and too
# few for a compaction to pay itself back.
read -r base latest turns <<EOF
$(printf '%s\n' "$sizes" | awk '
  NR == 1 { base = $1; count = 1; last = $1; next }
  $1 < last { base = $1; count = 1; last = $1; next }
  { count = count + 1; last = $1 }
  END { if (NR > 0) printf "%d %d %d", base, last, count }
')
EOF

[ -n "$turns" ] && [ "$turns" -ge 5 ] || { hook_say "$event" < /dev/null; exit 0; }

# T = B + sqrt(2 * g * (B + 400)), every size in thousands of tokens: the point
# where one more turn of re-reading the context costs what compacting would.
point="$(awk -v base="$base" -v latest="$latest" -v turns="$turns" '
  BEGIN {
    b = base / 1000
    c = latest / 1000
    g = (c - b) / (turns - 1)
    if (g <= 0) exit 1
    t = b + sqrt(2 * g * (b + 400))
    if (c <= t) exit 1
    printf "%d %d %.1f", c + 0.5, t + 0.5, g
  }
')" || { hook_say "$event" < /dev/null; exit 0; }

read -r now best growth <<EOF
$point
EOF

# Said once per session for each context that session grows, so a session
# already past the point is not told again on every prompt.
session="$(hook_field "$payload" session_id || printf 'no-session')"
plugin_mark_once "said/$session-$best" && { hook_say "$event" < /dev/null; exit 0; }

printf '[compact] %sk, best point %sk, +%sk a turn - /compact now\n' \
  "$now" "$best" "$growth" | hook_say "$event"
