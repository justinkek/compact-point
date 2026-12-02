# compact-point

Tells you the cheapest moment to type `/compact` in a Claude Code session. It
never compacts anything itself, and it calls no model.

## What it says

On a prompt, once per context, one line:

    [compact] 100k, best point 96k, +5.0k a turn - /compact now

That is about 35 tokens. It says nothing at all until the context passes the
point, and nothing twice for the same point in the same session.

## How it picks the point

Every number comes out of the transcript the session already writes. For each
turn, the context it was charged for is `input_tokens` plus
`cache_read_input_tokens` plus `cache_creation_input_tokens`.

    B = the context right after the last fall in size (a compaction, or the start)
    g = the average growth per turn since B
    T = B + sqrt(2 * g * (B + 400))

`T` is where one more turn of re-reading the context costs what compacting
would. Compacting costs about a tenth of the context in cached reads plus
about 8,000 tokens of summary at five times the input price, which is about
40,000 input-token-equivalents; a turn re-reads the context at a tenth of the
input price. Minimising `0.05 * (B + T) + (0.1 * T + 40) * g / (T - B)` gives
the line above.

With `B` at 30,000 and `g` at 5,000, `T` is about 96,000. The curve is flat
from 80,000 to 120,000, and costs about a fifth more at 60,000 or at 200,000.

## What it leaves alone

It says nothing before the fifth turn since `B`, because four turns neither
average a growth worth trusting nor leave enough session for a compaction to
pay itself back. It says nothing on a machine without `jq`, and nothing when
the transcript records no usage.

It cannot know how many turns are left, so it suggests and leaves the call to
you.

## Installing

See 🔗 [INSTALL.md](INSTALL.md), and 🔗 [COMPATIBILITY.md](COMPATIBILITY.md)
for what works where.
