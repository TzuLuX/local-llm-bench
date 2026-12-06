# Results with Ollama

Tests run on 5 December 2026 on a MacBook Pro M4 Max (14 CPU cores, 32 GPU cores) with
36 GB of memory (macOS 27.2.1, Ollama 0.40.21), driven by OpenCode 2.2.5 with
`BACKEND=ollama`.

Qwen4 and Gemma passed every short task, and so did NEO-CODER-MAX. gpt-oss failed `feature` 4
times out of 6. The efficiency ranking is Qwen4, gpt-oss, Gemma, NEO-CODER-MAX. The hard task,
`sheet`, was passed only by Qwen4, in all three runs (see
[The hard task](#the-hard-task-sheet)).

The short tasks were run on 5 December with the first version of the Ollama backend,
without the sandbox. `sheet` was run on 5 and 6 December with the sandbox on, using the
script as it was just before version 0.1.0: the same code, without the version line.

## Configuration

| Model | Released | Ollama tag | Quant | Sampling |
|---|---|---|---|---|
| Qwen4 | 4 December 2026 | `qwen4-35b:latest` | Q4_K_M | temp 1.0, top-p 0.95, top-k 20, min-p 0 |
| Gemma 4 26B-A4B | 2 April 2026 | `gemma4-26b-a4:latest` | Q5_K_M | temp 1.0, top-p 0.95, top-k 64 |
| NEO-CODER-MAX (Qwen3.8-27B) | 1 September 2026 | `qwen3.8-coder:27b` | Q4_K_M | the model's own (temp 0.6, top-p 0.95, top-k 20) |
| gpt-oss 20B | 5 August 2025 | `gpt-oss:20b` | MXFP4 | temp 1.0, top-p 1.0 |

The release date is the day the weights were published. For NEO-CODER-MAX it is that of its
repository on Hugging Face; the base model, Qwen3.8-27B, is of 14 August 2026.

The tags are the local names the models had on that Mac: only `gpt-oss:20b` exists under
that name in the Ollama library.

NEO-CODER-MAX is a community fine-tune of Qwen3.8-27B, in an "uncensored" variant: it is not
an official Qwen model. The file is
`Qwen3.8-27B-TurboFCFusion-735-882-Here-Uncen-NEO-CODER-MAX-Q4_K_M.gguf` (18 GB), from the
repository
`DavidAU/Qwen3.8-27B-TURBO-Fable-Cold-Fusion-735-882-Heretic-Uncensored-NEO-CODER-MAX-MTP-GGUF`
on Hugging Face. Ollama cannot pull it from there, because the repository name is longer
than the 80 characters it accepts: the file was downloaded and imported by hand under the
tag `qwen3.8-coder:27b`. In the CSV files the model is named `qwen-coder`.

Context of 32,768 tokens, three repetitions per task (`RUNS=3`). Gemma, NEO-CODER-MAX and
gpt-oss were tested twice, Qwen4 once:

| Folder in `results-ollama/` | Models | Notes |
|---|---|---|
| `20261205-155717` | Gemma, NEO-CODER-MAX, gpt-oss | Mac on battery, with other applications open at the start |
| `20261205-174733` | Gemma, NEO-CODER-MAX, gpt-oss | Mac plugged in, with no other applications |
| `20261205-190757` | Qwen4 | Mac plugged in, with no other applications |

The two tests of Gemma, NEO-CODER-MAX and gpt-oss give the same outcomes and the same
generation speed (Gemma 77.6 tokens/s in both): battery and open applications had no
measurable effect. The tables below combine the two tests, so for those models the values
are over 24 runs; for Qwen4 over 12.

## Summary

| | Qwen4 | gpt-oss | Gemma 4 | NEO-CODER-MAX |
|---|---|---|---|---|
| Tasks passed | 12/12 | 20/24 | 24/24 | 24/24 |
| Average time per run | 52 s | 60 s | 130 s | 169 s |
| Time for 12 runs | 10.3 min | 12.0 min | 25.9 min | 33.8 min |
| Generation speed | 63.1 tokens/s | 68.9 / 80.9 tokens/s | 77.6 tokens/s | 15.9 / 14.9 tokens/s |
| Turns per run | 8.2 | 16.5 | 12.8 | 8.5 |
| Tool calls per run | 8.9 | 15.5 | 11.8 | 11.1 |
| Failed tool calls | 0 | 34 | 1 | 1 |
| Tokens generated per run | 2,325 | 2,828 | 5,515 | 1,755 |
| Peak context | 16,871 tokens | 16,675 tokens | 16,351 tokens | 12,972 tokens |
| Memory used | 24.3 GB | 12.9 GB | 20.1 GB | 17.4 GB |
| Timeouts | 0 | 0 | 0 | 0 |
| Server errors | 0 | 4 | 0 | 0 |

Where there are two speed values they are those of the first and of the second test. Speed
is measured on the generation time reported by Ollama alone. The tokens generated include
the reasoning ones, which Ollama does not separate: this is why `reasoning_tokens` in the
CSV files is always 0.

Memory is that of the loaded model. In the first test the script reported for Gemma the
value given by Ollama, 0.6 GB, which leaves out the weights: the `models.csv` of that test
was left as it was. The corrected script measures 20.1 GB, the value of the second test.

## Times per task

Mean of the runs in seconds, with minimum and maximum in brackets.

| Task | Qwen4 | gpt-oss | Gemma 4 | NEO-CODER-MAX |
|---|---|---|---|---|
| `feature` | 49 (43–58) | 132 (78–246), 2/6 passed | 114 (87–153) | 240 (184–305) |
| `fixbug` | 25 (24–26) | 30 (21–40) | 90 (79–102) | 139 (96–238) |
| `refactor` | 35 (29–38) | 41 (36–49) | 97 (75–129) | 164 (143–200) |
| `wordfreq` | 98 (32–194) | 37 (26–60) | 218 (90–553) | 133 (103–165) |

## What the numbers say

- **Qwen4 is the most efficient.** It is not the fastest at generating, but it gets to the
  result in fewer turns and without a single failed call, so it finishes before the others
  on three tasks out of four.
- **gpt-oss is fast but imprecise.** It is the quickest on `wordfreq` and nearly level with
  Qwen4 on the simple tasks, but on `feature` it fails 4 times out of 6: its edits to the
  code often do not match the file. Twice it left `todo.py` with an indentation error, once
  it broke the `add` command and once it finished without adding the `stats` command. It
  also has 4 server errors, between malformed tool calls and failed context compactions.
- **Gemma is reliable but wordy.** It generates as fast as gpt-oss and never fails a task,
  but produces more tokens than the others. In one run of `wordfreq` it generated almost
  29,000 (553 s).
- **NEO-CODER-MAX is reliable but slow.** It uses few turns and few tokens, but it is a dense
  model with 27 billion parameters and generates at about 15 tokens/s.
- **The context of 32,768 tokens is enough:** no run went beyond 17,000.

## Comparison with the reference test

The [reference test](RESULTS.md) was run on a Mac Studio M1 Max with 64 GB and Unsloth
Studio. The models in common are Gemma and Qwen4, but with different quants, and for Qwen4
a different model too: Ollama's `qwen4-35b` has 56.4 billion parameters, Unsloth's
Qwen4-35B-A3B has 35.

| | Gemma, reference | Gemma, M4 Max | Qwen4, reference | Qwen4, M4 Max |
|---|---|---|---|---|
| Quant | UD-Q4_K_XL | Q5_K_M | UD-IQ4_XS | Q4_K_M |
| Tasks passed | 12/12 | 24/24 | 12/12 | 12/12 |
| Average time per run | 125 s | 130 s | 69 s | 52 s |
| Generation speed | 46.8 tokens/s | 77.6 tokens/s | 31.4 tokens/s | 63.1 tokens/s |
| Turns per run | 11.8 | 12.8 | 8.0 | 8.2 |
| Memory used | 19.2 GB | 20.1 GB | 22.0 GB | 24.3 GB |

On the M4 Max the models generate twice as fast or nearly so, but the times per run improve
much less: a good part of an agent's time goes into processing the context, which grows at
every turn, and into running commands. The behaviour of the models (turns, outcomes) is
nearly identical on the two machines.

## The hard task: `sheet`

Three runs per model, with the sandbox on, a context of 65,536 tokens and a limit of 30
minutes per run (`TASKS=sheet`, `RUNS=3`). Qwen4 was run on the evening of 5 December
(`20261205-222222`), the other three in the night of the 6th (`20261206-043703`).

| | Qwen4 | Gemma 4 | NEO-CODER-MAX | gpt-oss |
|---|---|---|---|---|
| Runs passed | **3/3** | 0/3 | 0/3 | 0/3 |
| Hidden tests passed | **72/72** | 51/72 | 35/72 | 10/72 |
| in the three runs | 24, 24, 24 | 21, 20, 10 | 12, 23, 0 | 0, 6, 4 |
| Runs stopped by the time limit | 1 | 1 | 2 | 0 |
| Average duration | 1,639 s | 1,467 s | 1,595 s | 358 s |
| Turns per run | 87.0 | 10.7 | 15.3 | 23.3 |
| Failed calls, in all | 0 | 3 | 3 | 15 |
| Tokens generated per run | 78,145 | 31,736 | 10,104 | 12,466 |
| Peak context | 49,429 tokens | 46,884 tokens | 26,329 tokens | 34,790 tokens |
| Server errors, in all | 1 | 8 | 2 | 4 |
| Generation speed | 61.7 tokens/s | 77.8 tokens/s | 13.9 tokens/s | 77.7 tokens/s |
| Memory used | 24.6 GB | 20.1 GB | 22.2 GB | 13.0 GB |

- **Qwen4 is the only one that completes the task, and it does so every time.** It works
  for a long time: 69–105 turns, with test files of its own of 357–453 lines, and even the
  third run, stopped by the time limit, has a correct module. The context did not go beyond
  49,500 tokens.
- **Gemma takes few, very long turns.** In 6–17 turns it generates 25,000–38,000 tokens,
  that is, it writes whole files in a single call. Seven times in all, across the three
  runs, Ollama did not recognise the call (`invalid arguments in call to tool "write"`) and
  the file was not written: each error costs a few minutes of generation. The first run
  finishes on its own with 21/24 in 909 s.
- **NEO-CODER-MAX is too slow for the limit.** At 13.9 tokens/s it generates at most about
  25,000 tokens in 30 minutes, against Qwen4's 70,000–86,000. The third run made two tool
  calls and then stayed in a single request until the limit, without writing anything
  (0/24); the second finished on its own with 23/24 in 1,185 s.
- **gpt-oss finishes early, with an incomplete module.** After 4–8 minutes it stops
  working, with 0, 6 and 4 tests out of 24. In two runs Ollama did not recognise the call
  that wrote the file (`error parsing tool call`).

**Ollama's errors weigh on the result.** The unrecognised writes concern Gemma and gpt-oss,
the two models that write the file in a single call, and the result may depend more on the
engine than on the model. A hint of this is the comparison with the
[reference test](RESULTS.md), where Gemma, with Unsloth and therefore llama.cpp, scores
65/72 with 23 turns per run and Qwen4 47/72. On the Mac Studio, moreover, the time limit
was reached in 7 runs out of 9; here in 4 out of 12.

| | Qwen4 | Gemma 4 |
|---|---|---|
| Reference: Mac Studio M1 Max, Unsloth | 47/72 (23, 0, 24) | 65/72 (20, 22, 23) |
| Mac M4 Max, Ollama | 72/72 (24, 24, 24) | 51/72 (21, 20, 10) |

The comparison is indicative: the machine, the engine, the quantisation and, for Qwen4, the
model too (56.4 billion parameters against 35) all change.

## Limits

- The four short tasks are too easy to tell the quality of Qwen4, Gemma and NEO-CODER-MAX
  apart: they always pass them. The ranking measures efficiency and discipline. Ability is
  measured by `sheet`.
- On `sheet` the results of Gemma and gpt-oss are affected by Ollama 0.40's errors in
  reading tool calls: they cannot be compared with another engine.
- The short tasks of Qwen4 were tested only once (12 runs), the others twice.
- With Qwen4 the system memory was at its limit: the model file is 36 GB, Ollama keeps 24
  in memory and reads the rest from disk when needed.
- The times hold for this machine: on another Mac the ratios between models matter more
  than the absolute values.
