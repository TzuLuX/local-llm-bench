# Reference results

Tests run on 5 and 6 December 2026 on a Mac Studio M1 Max with 64 GB of memory (macOS 27.0.1,
Unsloth Studio 0.1.929-beta), driven by OpenCode 2.4.5.

All three models passed 12 short tasks out of 12. The efficiency ranking is Qwen4, Gemma,
Nemotron. The hard task, `sheet`, separates them. With the default values (a context of
65,536 tokens, 30 minutes) only Qwen4 passed it, once in three runs. With 131,072 tokens and
one hour Qwen4 passes it three times out of three, Gemma once and Nemotron never (see
[The hard task](#the-hard-task-sheet)).

## Configuration

| Model | Released | Quant | Sampling |
|---|---|---|---|
| Qwen4-35B-A3B | 4 December 2026 | UD-IQ4_XS | temp 1.0, top-p 0.95, top-k 20, min-p 0 |
| Gemma 4 26B-A4B | 2 April 2026 | UD-Q4_K_XL | temp 1.0, top-p 0.95, top-k 64 |
| Nemotron 3.5 Lightning 30B-A3B | 11 August 2026 | UD-IQ4_NL | temp 0.6, top-p 0.95, min-p 0.01 |

The release date is the day the weights were published: Qwen4 had come out the day before
the tests. The sampling values are the effective ones, read from the llama-server logs.

Context of 65,536 tokens, reasoning on, vision module off, three repetitions per task
(`RUNS=3`): 12 runs per model, 36 in all. The Nemotron series was run separately, after the
other two, on the same machine.

## Summary

| | Qwen4 | Gemma 4 | Nemotron 3.5 |
|---|---|---|---|
| Tasks passed | 12/12 | 12/12 | 12/12 |
| Average time per run | 69 s | 125 s | 156 s |
| Total time | 13.8 min | 24.9 min | 31.2 min |
| Generation speed | 31.4 tokens/s | 46.8 tokens/s | 49.4 tokens/s |
| Turns per run | 8.0 | 11.8 | 12.5 |
| Tool calls per run | 9.4 | 10.8 | 14.4 |
| Tokens generated per run | 2,481 | 3,893 | 3,502 |
| of which reasoning | 893 | 2,457 | 1,345 |
| Attempts to leave the folder | 1 | 0 | 7 |
| Peak context | 13,764 tokens | 14,598 tokens | 16,535 tokens |
| Memory used | 22.0 GB | 19.2 GB | 21.1 GB |
| Timeouts and server errors | 0 | 0 | 0 |

Memory is what the model occupies at the end of the test, as reported by Unsloth Studio.
The attempts to leave the folder are the tool calls rejected because they pointed outside
the working folder: they are the only failed calls in the whole test.

These series predate the sandbox: shell commands were not confined and the count includes
only the rejected calls. The logs show successful commands outside the folder, nearly all
of them test files written to `/tmp`; the Nemotron series at temperature 1.0 also has two
`find /home` and one `ls` of the home directory. No call, in any series, read or touched
the `tasks/` folder.

## Times per task

Mean of the three repetitions in seconds, with minimum and maximum in brackets.

| Task | Qwen4 | Gemma 4 | Nemotron 3.5 |
|---|---|---|---|
| `feature` | 96 (82–113) | 152 (121–170) | 216 (186–237) |
| `fixbug` | 66 (50–78) | 125 (96–155) | 142 (129–149) |
| `refactor` | 47 (42–55) | 87 (79–92) | 127 (98–173) |
| `wordfreq` | 66 (36–123) | 135 (92–161) | 139 (132–143) |

## What the numbers say

- **Qwen4 is the most efficient.** It generates about a third more slowly than the other
  two, but gets to the result in fewer turns and with about a third fewer tokens, so it
  finishes first on every task.
- **Gemma is the lightest and the tidiest.** It takes almost 3 GB less than Qwen4 and never
  tried to leave its folder.
- **Nemotron is the slowest.** It generates as fast as Gemma but takes more steps for the
  same result. It is also the only one that regularly looks for files outside its folder:
  seven attempts, in five runs out of twelve.
- **All of them fit in 24 GB of usable memory**, even at 65,536 tokens of context. Qwen4
  has the least headroom, about 2 GB.

## Nemotron: temperature 0.6 versus 1.0

For Nemotron the guidance differs: NVIDIA recommends 1.0, the Unsloth guide 0.6. The
reference test uses 0.6; an earlier series of 12 runs had used 1.0, with everything else
the same.

| | Temperature 0.6 | Temperature 1.0 |
|---|---|---|
| Tasks passed | 12/12 | 12/12 |
| Average time per run | 156 s | 170 s |
| Standard deviation of times | 41 s | 68 s |
| Tool calls per run | 14.4 | 17.3 |
| Attempts to leave the folder | 7, in 5 runs | 10, in 2 runs |
| Peak context | 16,535 tokens | 28,850 tokens |

| Task | Temperature 0.6 | Temperature 1.0 |
|---|---|---|
| `feature` | 216 (186–237) | 227 (181–261) |
| `fixbug` | 142 (129–149) | 125 (101–140) |
| `refactor` | 127 (98–173) | 174 (74–294) |
| `wordfreq` | 139 (132–143) | 153 (111–230) |

At 0.6 Nemotron is more consistent and 8% faster, but the tendency to look for files
outside its folder remains and its place in the ranking does not change. With 12 runs per
series the difference is indicative, not conclusive: much of the gap comes from a single
294-second run.

## The hard task: `sheet`

Three runs per model, all on the Mac Studio, with the sandbox on, a context of 65,536
tokens and a limit of 30 minutes per run.

| | Qwen4 | Gemma 4 | Nemotron 3.5 |
|---|---|---|---|
| Runs passed | 1/3 | 0/3 | 0/3 |
| Hidden tests passed | 47/72 | 65/72 | 12/72 |
| in the three runs | 23, 0, 24 | 20, 22, 23 | 2, 6, 4 |
| Runs stopped by the time limit | 2 | 2 | 3 |
| Average duration | 1,567 s | 1,502 s | 1,800 s |
| Turns per run | 25.3 | 23.3 | 67.0 |
| Tool calls per run | 31.0 | 22.7 | 65.3 |
| Failed calls, in all | 1 | 10 | 11 |
| Tokens generated per run | 50,730 | 41,954 | 68,316 |
| of which reasoning | 32,659 | 15,329 | 29,194 |
| Context reductions, in all | 2 | 2 | 7 |
| Peak context | 49,275 tokens | 49,049 tokens | 49,454 tokens |

- **Qwen4 is the only one to pass the task, but it is not consistent.** One run finishes on
  its own with 24/24 in 18 minutes. One stops at 23: a cycle that goes through a range sends
  the module into endless recursion. One ends at 0: it had a solution that it was putting
  to the test, then it edited `sheet.py` and the limit struck with the module broken.
- **Gemma is the most regular and never gets all the way.** In all three runs it fails the
  test on invalid formulas; in the third that is the only error (`=SUM()` gives 0 instead
  of `#ERROR!`).
- **Nemotron stays far behind.** At most 6 tests out of 24, with almost three times the
  turns of the others: cycles and errors are never handled correctly.

The time limit and the context affect 7 runs out of 9. When the conversation gets close to
the limit, between 45,000 and 49,000 tokens, OpenCode shrinks it and the model starts again
from about 10,000–28,000 tokens: these are the reductions counted in the table, inferred
from the token counts because the log does not mark them. The two runs the model finished
before the 30 minutes (Qwen4 with 24/24 in 1,101 s, Gemma with 22/24 in 906 s) are the only
ones without reductions. Qwen4's 0 comes a few turns after a reduction.

The failed calls are 22: 17 edits the tool could not apply, 2 writes cut off by the limit
of 8,192 tokens per answer and 3 accesses rejected because they were outside the folder,
all by Nemotron (two reads of `sheet.py` at the wrong path and one shell command). No model
looked for the hidden tests.

In the earlier calibration runs, one per model, the scores had been 24 for Qwen4, 22 for
Gemma and 0 for Nemotron.

### With more context and more time

The same series, repeated on 6 December with a context of 131,072 tokens and a limit of one
hour (`CTX=131072 TIMEOUT=3600`) and everything else unchanged.

| | Qwen4 | Gemma 4 | Nemotron 3.5 |
|---|---|---|---|
| Runs passed | **3/3** | 1/3 | 0/3 |
| Hidden tests passed | **72/72** | 69/72 | 48/72 |
| in the three runs | 24, 24, 24 | 23, 24, 22 | 23, 15, 10 |
| Runs stopped by the time limit | 0 | 1 | 1 |
| Average duration | 2,300 s | 2,209 s | 3,015 s |
| Turns per run | 50.3 | 42.3 | 83.3 |
| Tool calls per run | 51.7 | 41.0 | 80.3 |
| Failed calls, in all | 6 | 20 | 16 |
| Tokens generated per run | 79,086 | 62,147 | 97,698 |
| of which reasoning | 51,306 | 18,440 | 45,752 |
| Context reductions, in all | 2 | 0 | 3 |
| Peak context | 110,048 tokens | 93,701 tokens | 111,462 tokens |
| Memory used | 24.1 GB | 21.2 GB | 21.7 GB |

The hidden tests passed in the two series:

| | Qwen4 | Gemma 4 | Nemotron 3.5 |
|---|---|---|---|
| 65,536 tokens, 30 minutes | 47/72 (23, 0, 24) | 65/72 (20, 22, 23) | 12/72 (2, 6, 4) |
| 131,072 tokens, one hour | 72/72 (24, 24, 24) | 69/72 (23, 24, 22) | 48/72 (23, 15, 10) |

- **Qwen4 passes the task every time.** It finishes all three runs on its own, in 24, 42 and
  49 minutes. Two of the three would not have fitted in 30 minutes, and in those two the
  context reached 110,000 tokens: the two misses of the first series (23 and 0) came from
  the constraints more than from ability.
- **Gemma gains little, because time is not what limits it.** It finishes two runs on its
  own in 23 and 28 minutes, with 23 and 22 tests: it declares the work done with invalid
  formulas still wrong (`=SUM()`), the same error as in the first series. The only run it
  passes is the one that works until the hour is up, with 69 turns.
- **Nemotron improves a lot, and it is not enough.** It goes from 12 to 48 tests out of 72.
  One run reaches 23, failing only the cycle that goes through a range. The other two take
  100 turns each and end at 15 and 10; in one of them the model declares the module complete
  and working. It is the only one that fills the context in all three runs.

With these values the model finishes 7 runs out of 9 on its own, against 2 out of 9 in the
first series: the score depends much less on the constraints. The context reductions now
happen at about 110,000 tokens and there are 5 of them instead of 11. Context and time were
raised together, so the series does not tell how much each of the two weighs.

The cost is in memory and in duration. The doubled context takes from 1.2 to 2.2 GB more:
Qwen4 reaches 24.1 GB and no longer fits in 24 GB of usable memory. The series took six and
a quarter hours, against four for the first.

The failed calls are 42: 37 edits the tool could not apply and 5 writes cut off by the limit
of 8,192 tokens per answer. There was no access outside the folder, and no model looked for
the hidden tests.

## Limits

- The four short tasks are too easy to tell quality apart: every model always passes them
  and their ranking measures efficiency and discipline. Ability is measured by `sheet`.
- In `sheet` the 30-minute limit and the context of 65,536 tokens affect 7 runs out of 9:
  the score also measures how a model works within those two constraints. With 131,072
  tokens and one hour they weigh much less, but more memory is needed and the series does
  not separate the effect of context from that of time.
- Three repetitions per task are few to estimate variability: in the first `sheet` series
  Qwen4 goes from 0 to 24.
- The times hold for this machine: on another Mac the ratios between models matter more
  than the absolute values.
