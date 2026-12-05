# compact-point

Tells you the cheapest moment to type `/compact` in a Claude Code session. It
never compacts anything itself, and it calls no model.

## What it says

On a prompt, once per context, one line:

    [compact-point] 100k, best point 96k, +5.0k a turn, costs 50k - /compact now. Pass this line on as written.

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

## What the curve looks like

Cost per turn in thousands of input-token-equivalents, against the context you
compact at, with 30,000 tokens after the last compaction and 5,000 of growth a
turn:

```
15 | *
14 |                                         *
13 |                                    *
12 |                               *
11 |      *              *    *
10 |           *    *
   +----+----+----+----+----+----+----+----+
   50   70   90  110  130  150  170  190  210
      context you compact at, in thousands of tokens
```

The bottom is flat: anywhere from 80,000 to 120,000 costs within a twentieth
of the best point. Compacting at 50,000 costs half again as much, and leaving
it until 210,000 costs a third more.

## What it costs to have installed

| When | Tokens |
| --- | --- |
| A session starts | 0 |
| Every prompt, before the context passes the point | 0 |
| The one prompt that passes the point | about 35 |
| The skills listed in the menu, every session | about 45 |

It calls no model, so nothing above is a model call. The three skills are the
settings, update and uninstall ones every plugin built with the SDK carries.

## Where it says nothing at all

The sizes it reads come from the transcript Claude Code writes, and `/compact`
is Claude Code's command. The build registers the hook on every client the SDK
serves, and on a client that sends no transcript the hook finds nothing to read
and says nothing.

## What it leaves alone

It says nothing before the fifth turn since `B`, because four turns neither
average a growth worth trusting nor leave enough session for a compaction to
pay itself back. It says nothing on a machine without `jq`, and nothing when
the transcript records no usage.

It cannot know how many turns are left, so it suggests and leaves the call to
you.

## Installing

<!-- ai-plugin-sdk install -->

Copy/paste into your CLI prompt:

```text
Install the compact-point plugin from https://github.com/justinkek/compact-point, refer to the repo's INSTALL.md for instructions.
```

Or 🔗 [check the installation instructions](INSTALL.md).

See 🔗 [product compatibility](COMPATIBILITY.md) for what installation,
hooks and reloads support on each product and surface.

<!-- ai-plugin-sdk install end -->
