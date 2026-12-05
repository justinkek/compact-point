#!/usr/bin/env bash

payload="$(cat)"

. "$(dirname "$0")/lib/payload.sh"
. "$(dirname "$0")/lib/state.sh"
. "$(dirname "$0")/lib/say.sh"

event="$(hook_event_of "$payload")"
say_nothing() { hook_say "$event" < /dev/null; exit 0; }

command -v jq >/dev/null 2>&1 || say_nothing

transcript="$(hook_field "$payload" transcript_path || true)"
[ -n "$transcript" ] && [ -f "$transcript" ] || say_nothing

context_each_turn="$(jq --raw-output '
  select(.message.usage != null)
  | .message.usage
  | ((.input_tokens // 0) + (.cache_read_input_tokens // 0) + (.cache_creation_input_tokens // 0))
  | select(. > 0)
' "$transcript" 2>/dev/null)"

[ -n "$context_each_turn" ] || say_nothing

since_the_last_fall() {
  awk '
    NR == 1 || $1 < last { base = $1; counted = 1; last = $1; next }
    { counted = counted + 1; last = $1 }
    END { if (NR > 0) printf "%d %d %d", base, last, counted }
  '
}

read -r after_compaction now_at turns_counted <<EOF
$(printf '%s\n' "$context_each_turn" | since_the_last_fall)
EOF

turns_a_compaction_pays_back=5
[ -n "$turns_counted" ] && [ "$turns_counted" -ge "$turns_a_compaction_pays_back" ] || say_nothing

where_the_cost_turns="$(awk -v after="$after_compaction" -v now="$now_at" -v turns="$turns_counted" '
  BEGIN {
    base = after / 1000
    context = now / 1000
    growth = (context - base) / (turns - 1)
    if (growth <= 0) exit 1
    point = base + sqrt(2 * growth * (base + 400))
    if (context <= point) exit 1
    printf "%d %d %.1f %d", context + 0.5, point + 0.5, growth, 0.1 * context + 40 + 0.5
  }
')" || say_nothing

read -r context point growth costs <<EOF
$where_the_cost_turns
EOF

session="$(hook_field "$payload" session_id || printf 'no-session')"
plugin_mark_once "said/$session-$point" && say_nothing

printf '[compact-point] %sk, best point %sk, +%sk a turn, costs %sk - /compact now. Pass this line on as written.\n' \
  "$context" "$point" "$growth" "$costs" | hook_say "$event"
