# Local LLM Bench

**A benchmark for local language models used as coding agents.**

![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Linux-lightgrey)
![Shell](https://img.shields.io/badge/shell-bash-4EAA25)
![Models](https://img.shields.io/badge/models-Unsloth%20Studio%20%7C%20Ollama-blue)
![Agent](https://img.shields.io/badge/agent-OpenCode%202.x-orange)

> We make local LLMs compete as autonomous coding agents: OpenCode has them write, fix and
> refactor code, served by Unsloth Studio or Ollama, and a script checks by itself which ones
> passed the tests, how long they took and at how many tokens per second.

It works with two model servers on an equal footing: Unsloth Studio, with any GGUF model it
can load from Hugging Face, and Ollama, with any installed model that supports tools. Adding
a model is one line in a text file. [Backends](#backends) says what changes between the two.

It was built to compare Gemma 4, Nemotron 3.5 and Qwen4 on a Mac with 24 GB of usable
memory. The results obtained so far are in [RESULTS.md](RESULTS.md) for Unsloth Studio and
in [RESULTS-ollama.md](RESULTS-ollama.md) for Ollama.

## Contents

- [How it works](#how-it-works)
- [Features](#features)
- [Backends](#backends)
- [Quick start](#quick-start)
- [Requirements](#requirements)
- [Usage](#usage)
- [Models](#models)
- [Tasks](#tasks)
- [Results](#results)
- [Isolation and security](#isolation-and-security)
- [Troubleshooting](#troubleshooting)
- [Repository layout](#repository-layout)
- [License](#license)

## How it works

```mermaid
flowchart LR
    M["model list"] --> B["bench.sh"]
    T["tasks/"] --> B
    B -->|"loads the model"| U["Unsloth Studio or Ollama"]
    B -->|"starts the agent"| O["OpenCode"]
    O <-->|"requests"| U
    O -->|"writes the code"| W["isolated folder"]
    W --> C{"check.sh"}
    C --> R["results.csv"]
```

For each model in the list, `bench.sh`:

1. downloads it if it is missing and loads it into the model server;
2. measures its generation speed;
3. runs every task several times, each in an isolated folder, letting OpenCode work on its
   own;
4. checks the result with the task's `check.sh` and records the outcome, times, tokens and
   tool calls;
5. unloads it from memory and moves on to the next one.

## Features

- **Two backends on an equal footing.** Unsloth Studio or Ollama, with the same tasks, the
  same checks and the same sandbox.
- **Any model.** The list is a text file, one line per model.
- **Automatic checking.** Every task has an objective check: nothing is judged by eye.
- **A hard task with hidden tests** and partial credit, to tell models apart when they all
  pass the easy tasks.
- **Sandboxed runs.** The agent runs in a kernel sandbox that costs no memory: it sees its
  own working folder, not your home directory nor the tasks with their hidden tests.
- **Comparisons that hold across machines.** The script sets sampling parameters and context
  length for every model, so they do not depend on the local settings of the model server.
- **Useful metrics.** Outcome, score, duration, turns, successful and failed tool calls,
  tokens generated, peak context, tokens per second, memory used.
- **Few dependencies.** bash, curl, jq, python3, git and, on Linux, bubblewrap.

## Backends

The backend is chosen with `BACKEND`. Tasks, checks, sandbox and result files are the same
with both; what changes is how models are named, loaded and measured.

| | Unsloth Studio | Ollama |
|---|---|---|
| Selected with | `BACKEND=unsloth`, the default | `BACKEND=ollama` |
| What must be running | Unsloth Studio, with an API key | Ollama (the app, or `ollama serve`) |
| Model list | [`models.conf`](models.conf): GGUF repository on Hugging Face and quant | [`models-ollama.conf`](models-ollama.conf): Ollama tag |
| Missing models | Downloaded by the script | Pulled by the script |
| Sampling | Sent with every request | Fixed in a temporary alias of the model |
| Context length (`CTX`) | Set when the model is loaded | Fixed in the same alias (`num_ctx`) |
| `gen_tokens_per_s` | Tokens over the whole time of a fixed request | Tokens over generation time alone: slightly higher |
| `memory_gb` | Memory in use as reported by Studio | Size of the loaded model as reported by Ollama |
| `reasoning_tokens` | Counted separately from `out_tokens` | Always 0: they are inside `out_tokens` |
| When the context fills up | The server returns an error, counted in `errors` | Ollama drops the start of the conversation without an error |
| Server address | `UNSLOTH_URL` | `OLLAMA_URL` |
| Tested with | Studio 0.1.929-beta on macOS 27, also driven from Linux | Ollama 0.40 on macOS 27 |

Engines, quants and measurements differ, so results obtained with one backend are
indicative when set against the other, not like for like.

### Notes on Unsloth Studio

- **Sampling belongs in `models.conf`**, not in the Studio settings. Studio replaces the
  parameters passed when the server starts with the ones it has saved for each model, which
  differ from one machine to the next; the script therefore sends them with every request,
  where they take precedence.
- **Studio's HTTP API** is what the script uses to download, load and unload models, so a
  later version of Studio may need adjustments.
- **The API key** is not written to disk, but it is in the agent's environment (see
  [Isolation and security](#isolation-and-security)).

### Notes on Ollama

- **Temporary alias.** For each model the script creates an alias `bench-<name>` with the
  context (`num_ctx = CTX`) and the sampling fixed, loads it, and at the end unloads and
  deletes it. The alias does not duplicate the weights. It is needed because OpenCode talks
  to Ollama through the OpenAI-compatible API, which cannot set the context length.
- **Tools.** A model must support tools to work as an agent: check with
  `ollama show <tag>`.
- **Memory.** If part of the model does not fit on the GPU, `memory_gb` shows it in
  brackets, for example `36.5 (gpu:27.1)`: part of the model runs on the CPU and the times
  are not comparable. For some models Ollama 0.40 leaves the weights out of the size it
  reports; when the value is under half the weights file the script adds the file to it,
  which needs Ollama on the same machine.
- **Full context.** Since Ollama cuts the conversation silently, watch `peak_ctx_tokens`:
  if it gets close to `CTX`, run again with a larger context. It matters most for `sheet`,
  which goes beyond 45,000 tokens.
- **Tool calls.** In the `sheet` runs Ollama 0.40 did not recognise some of the calls in
  which a model wrote a whole file (see [RESULTS-ollama.md](RESULTS-ollama.md)).
- **Server settings**, such as `OLLAMA_FLASH_ATTENTION` and `OLLAMA_KV_CACHE_TYPE`: they
  stay as you started Ollama with. If you change them, note it next to the results.

## Quick start

```sh
git clone https://github.com/TzuLuX/local-llm-bench.git && cd local-llm-bench
```

With Unsloth Studio:

```sh
# In another terminal: start Unsloth Studio and create an API key (see Usage)
unsloth studio

# Trial run: one model, two short tasks
export UNSLOTH_API_KEY=sk-unsloth-...
RUNS=1 TASKS="wordfreq fixbug" ./bench.sh gemma
```

With Ollama:

```sh
# Ollama must be running: the app, or `ollama serve` in another terminal

# Trial run: one model, two short tasks
export BACKEND=ollama
RUNS=1 TASKS="wordfreq fixbug" ./bench.sh gpt-oss
```

The trial run takes a few minutes, plus the model download the first time (17 GB for
`gemma` with Unsloth Studio). If it ends with two `PASS` lines, everything works and you can
start the full test.

## Requirements

| What | Notes |
|---|---|
| A model server | [Unsloth Studio](https://unsloth.ai/docs) (`curl -fsSL https://unsloth.ai/install.sh \| sh`) or [Ollama](https://ollama.com). It can also run on another machine on the network |
| [OpenCode](https://opencode.ai) 2.x | `brew install opencode`, or `curl -fsSL https://opencode.ai/install \| bash` |
| `bash`, `curl`, `jq`, `python3`, `git` | On macOS: `xcode-select --install` for `python3` and `git`; `jq` ships with recent versions, otherwise `brew install jq` |
| Sandbox | On Linux `bwrap` (package `bubblewrap`); on macOS `sandbox-exec`, which ships with the system |
| Disk space | About 70 GB for the three models of the Unsloth Studio list, about 90 GB for the four of the Ollama list |
| Memory | About 24 GB usable for the reference models at the default context |

> [!NOTE]
> The script has been tested with Unsloth Studio in two setups: from Linux against a Studio
> running on a Mac, and entirely on a Mac (macOS 27, OpenCode installed with Homebrew). With
> Ollama it has been tested on a Mac, with Ollama on the same machine.

## Usage

### Preparation

With Unsloth Studio:

1. Start it with `unsloth studio` and leave it open.
2. Open <http://127.0.0.1:8888>. On first start it asks you to set a password.
3. Create an API key: avatar at the bottom left → Settings → API → Create. The key starts
   with `sk-unsloth-` and is shown only once.

With Ollama:

1. Start the app, or run `ollama serve` and leave it open. No key or account is needed.
2. Optionally pull the models beforehand with `ollama pull <tag>` (see [Models](#models)).

In both cases close heavy applications: the reference models use nearly all the memory of
a 36 GB Mac.

### Running

Tell the script which backend to use, once per terminal:

```sh
export UNSLOTH_API_KEY=sk-unsloth-...   # Unsloth Studio
export BACKEND=ollama                   # or Ollama
```

From here on the commands are the same for both.

```sh
./bench.sh
```

With no arguments it tests every model in the list on every task, three times each. To
narrow it down:

```sh
# Only some models: their names at the end of the command
./bench.sh gemma qwen4

# Only some tasks
TASKS="sheet" ./bench.sh

# The model server on another machine
UNSLOTH_URL=http://mac-studio.local:8888 ./bench.sh
```

Do not use the machine that hosts the models for anything else during the test: it would
distort times and memory. On macOS the script prevents idle sleep while it runs; on a laptop
keep it plugged in and do not close the lid.

### Options

| Variable | Default | Meaning |
|---|---|---|
| `BACKEND` | `unsloth` | The model server: `unsloth` or `ollama` |
| `UNSLOTH_API_KEY` | (required with Unsloth Studio) | Unsloth Studio API key |
| `UNSLOTH_URL` | `http://127.0.0.1:8888` | Address of Unsloth Studio |
| `OLLAMA_URL` | `http://127.0.0.1:11434` | Address of Ollama. A remote Ollama has not been tested |
| `MODELS_FILE` | `models.conf` or `models-ollama.conf` | List of models to test |
| `RUNS` | `3` | Repetitions of each task |
| `TASKS` | all | Names of the tasks to run, separated by spaces |
| `CTX` | `65536` | Context length in tokens |
| `TIMEOUT` | `1800` | Seconds allowed for each run |
| `SANDBOX` | `1` | `0` runs the agent without the sandbox |

About context: at 65,536 tokens the reference models take from 13 to 25 GB. A smaller
context, for example `CTX=32768`, lowers the memory used and is enough for the short tasks,
which nearly always stay under 17,000 tokens. It is not enough for `sheet`: even at 65,536
tokens nearly every run reaches the point where OpenCode shrinks the conversation to make
room (see [RESULTS.md](RESULTS.md#the-hard-task-sheet)). With `CTX=131072 TIMEOUT=3600` the
constraints weigh much less, and Qwen4 passes `sheet` three times out of three instead of
once, but the three models of the Unsloth Studio list take from 21 to 24 GB and the series
lasts more than six hours.

### Following progress

Start the test saving the output to a file as well:

```sh
./bench.sh 2>&1 | tee bench.log
```

Then, from a second terminal in the same folder:

```sh
watch -n 30 tail -n 5 bench.log
```

Each line shows progress, model, task and outcome:

```
  [14/45] nemotron  feature   run 2: PASS in 181s
```

On macOS `watch` is not preinstalled (`brew install watch`); `tail -f bench.log` does the
job too.

### Duration

It depends on the machine more than on the backend. With three models and the default
values there are 45 runs. On a Mac Studio M1 Max the four short tasks take from one to four
minutes per run, about an hour and a quarter in all. `sheet` is much longer: on that machine
7 runs out of 9 used the whole 30-minute limit, so its nine runs add about four and a half
hours.

It is therefore best to proceed in two steps:

```sh
# First the short tasks: about an hour and a quarter
TASKS="wordfreq fixbug refactor feature" ./bench.sh

# Then the hard task: up to four and a half hours (an hour and a half with RUNS=1)
TASKS=sheet ./bench.sh
```

## Models

Each backend has its own list, in the same format:

```
name|model|quant|sampling options (JSON)
```

- **Name**: a label of your choice, without spaces. It is what you pass to `bench.sh` and
  what appears in the results.
- **Model and quant**: with Unsloth Studio, a GGUF repository on Hugging Face and one of
  the quants it contains; with Ollama, a tag, and `-` as the quant to have it read from
  Ollama.
- **Sampling**: the values recommended by whoever published the model, usually on its
  Hugging Face card. With Ollama `{}` keeps the model's own.

Lines starting with `#` are ignored; to keep several separate lists use
`MODELS_FILE=other.conf`. Before adding a model check that it fits in the available memory:
roughly the size of the file plus a few GB for the context. If it does not fit, the script
skips it with `load failed`.

### The Unsloth Studio list

[`models.conf`](models.conf) holds three models chosen to fit in 24 GB. The script
downloads them on first use.

| Name | Model | Quant | Download | Memory at 65,536 tokens |
|---|---|---|---|---|
| `gemma` | Gemma 4 26B-A4B | UD-Q4_K_XL | 17 GB | 19.2 GB |
| `nemotron` | NVIDIA Nemotron 3.5 Lightning 30B-A3B | UD-IQ4_NL | 21 GB | 21.1 GB |
| `qwen4` | Qwen4-35B-A3B | UD-IQ4_XS | 32 GB | 22.0 GB |

A line looks like this:

```
gemma|unsloth/gemma-4-26B-A4B-it-GGUF|UD-Q4_K_XL|{"temperature":1.0,"top_p":0.95,"top_k":64}
```

### The Ollama list

[`models-ollama.conf`](models-ollama.conf) holds four models that anyone can pull. A tag is
anything `ollama pull` accepts: a model of the Ollama library, or a GGUF file on Hugging
Face written as `hf.co/<repository>:<quant>`.

| Name | Ollama tag | Quant | Download |
|---|---|---|---|
| `gemma` | `hf.co/unsloth/gemma-4-26B-A4B-it-GGUF:UD-Q4_K_XL` | UD-Q4_K_XL | 18 GB |
| `nemotron` | `hf.co/unsloth/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-GGUF:UD-IQ4_NL` | UD-IQ4_NL | 21 GB |
| `qwen4` | `qwen4:35b-a3b` | Q4_K_M, or NVFP4 on Apple Silicon | 37 GB |
| `gpt-oss` | `gpt-oss:20b` | MXFP4 | 14 GB |

`gemma` and `nemotron` are the same files as in the Unsloth Studio list, with the same
sampling. `qwen4` is not: its GGUF repository on Hugging Face holds split files, which
Ollama cannot pull. The build in the Ollama library is the same model with another
quantisation: the 56 billion parameters that Ollama shows are the total with the n-gram
table and MTP, while "35B" counts the main model only. On a Mac with Apple Silicon, Ollama
0.40 pulls it as an NVFP4 build for its MLX engine instead of the Q4_K_M GGUF file.

All four passed `wordfreq` through Ollama 0.40.21 on a Mac Studio M1 Max. The results in
[RESULTS-ollama.md](RESULTS-ollama.md) were obtained with other builds of these models: see
the configuration table there.

From Hugging Face, Ollama pulls only repositories whose GGUF files are not split and whose
name, not counting the account, is at most 80 characters long. For any other model, download
the file yourself, import it with `ollama create` and pass the script the tag you gave it.

The script pulls a missing model by itself, but a download of this size is easier to follow
with `ollama pull <tag>` beforehand.

To test any other installed model pass its tag on the command line:

```sh
BACKEND=ollama RUNS=1 ./bench.sh gpt-oss some-model:latest
```

A tag passed this way uses the model's own sampling and appears in the results with the tag
as its name (each `:` or `/` becomes `-`). To fix its sampling, add a line to
`models-ollama.conf`:

```
gpt-oss|gpt-oss:20b|-|{"temperature": 1.0, "top_p": 1.0}
```

## Tasks

| Task | What it asks | Difficulty | Check |
|---|---|---|---|
| `wordfreq` | Write from scratch a script that counts the words in a file | Low | Output comparison |
| `fixbug` | Fix the bugs in a module until the tests pass | Low | The module's tests, restored before the check |
| `refactor` | Move a function duplicated in three files into a shared module | Low | Tests and no duplicates left |
| `feature` | Add an option and a command to a small existing program | Low | Running the commands |
| `sheet` | Implement a spreadsheet evaluator from a written specification | High | 24 hidden tests |

The four short tasks measure efficiency and discipline: the reference models always pass
them, and the difference is in how long and how many steps they take. To tell them apart on
ability there is `sheet`.

### The hard task: `sheet`

The model receives only [`SPEC.md`](tasks/sheet/seed/SPEC.md), the specification of a small
spreadsheet, and must write `sheet.py`: formulas with operator precedence, the functions
`SUM`, `MIN` and `MAX` over ranges, four kinds of error and circular references.

The check uses 24 hidden tests, which the model cannot read because the sandbox hides the
whole `tasks/` folder from it: it has to work out the cases from the specification and check
itself. The task is passed only with 24 out of 24; the `score` column records how many
tests passed, so models can be told apart even when none gets all the way.

The specification contains a few rules where the most obvious solution is wrong:

- **Circular references.** They must be recognised from the references written in the
  formulas, not from the values. A solution that discovers them during evaluation gets the
  case `=1/0+B1` wrong, where the division error comes before the cycle; one that does not
  handle them sends itself into infinite recursion. A solution that detects cycles during
  evaluation, written on purpose to calibrate the tests, passes 23 out of 24.
- **Precedence among errors.** If a formula runs into more than one, the leftmost wins;
  inside a range the cells are read row by row.
- **Text inside and outside ranges.** Inside a range it is ignored, elsewhere it produces
  `#VALUE!`.
- **Grid limits.** `A0`, `A100` and `AA1` make the formula invalid: they are not empty
  cells.
- **Invalid formulas.** They refer to no cell, so `=A1+` written in `A1` is `#ERROR!` and
  not a cycle.

Each hidden test has a 5-second limit: a solution that enters an infinite loop loses that
test without blocking the benchmark. A module that cannot be loaded, for example because of
a syntax error left halfway through an edit, gets a score too: 0 out of 24.

The tests are hidden from the agent, not from the world: they are public in this
repository. A model trained on it, or an agent with web access, may have seen them.

### Adding a task

Create a folder in `tasks/` with:

| File | Contents |
|---|---|
| `prompt.txt` | The request passed to the model |
| `seed/` | The starting files copied into the working folder (optional) |
| `check.sh` | The check: run from the working folder, it receives the task folder as its first argument and exits with 0 if the task is passed |

For partial credit, `check.sh` can print a line `SCORE passed/total`. Material the model
must not see, such as hidden tests, goes in the task folder but outside `seed/`. The check
must not write inside `tasks/`.

## Results

At the end the script prints a summary and saves everything in `results/<date-time>/`:

| File | Contents |
|---|---|
| `results.csv` | One line per run |
| `models.csv` | Generation speed and memory used per model |
| `<model>/<task>-<n>/` | The files the model produced in that run |
| `<model>/<task>-<n>.jsonl` | The complete OpenCode log |
| `<model>/<task>-<n>.check` | The output of the check |

<details>
<summary>Columns of <code>results.csv</code></summary>

| Column | Meaning |
|---|---|
| `model`, `quant`, `task`, `run` | What was run |
| `pass` | 1 if the task's check passed |
| `seconds` | Duration of the run |
| `timed_out` | 1 if it was stopped by `TIMEOUT` |
| `steps` | Model turns |
| `tool_calls`, `tool_errors` | Calls to OpenCode's tools and how many failed |
| `out_tokens`, `reasoning_tokens` | Answer tokens and reasoning tokens generated, counted separately |
| `peak_ctx_tokens` | Peak context reached |
| `errors` | Errors returned by the server |
| `score` | Checks passed out of the total: `1/1` or `0/1` for pass-or-fail tasks, the count of hidden tests for `sheet` |

</details>

To compare two machines you need `results.csv` and `models.csv`. The reference results are
in [RESULTS.md](RESULTS.md) for Unsloth Studio and in [RESULTS-ollama.md](RESULTS-ollama.md)
for Ollama.

Why the Qwen4 file takes 32 GB on disk and 22 GB in memory is explained by a page with
charts and animated diagrams: [`docs/qwen4/index.html`](docs/qwen4/index.html). It is a
self-contained page: clone the repository and open it in a browser.

## Isolation and security

OpenCode runs with automatic approval of permissions: the model creates files and runs
shell commands without asking for confirmation. For this reason the agent, with every
command it starts, is shut in a kernel sandbox: `bwrap` on Linux, `sandbox-exec` on macOS.
It uses no virtual machines or background services, so it takes no memory from the models.

| What | Inside the sandbox |
|---|---|
| Working folder of the run | Read and write |
| Private home, created for the run and deleted at the end | Read and write |
| Your home directory | Not accessible |
| The project: `tasks/` with the hidden tests, and the other runs | Not accessible |
| Rest of the system | On Linux read-only; on macOS with your user's permissions |
| `/tmp` | On Linux private; on macOS shared |
| Environment variables | Only `PATH`, locale, address and key of the model server |
| Network | Open: it is needed to reach the model server |

In addition:

- **Self-test at start.** The script checks that `python3`, `git` and OpenCode work inside
  the sandbox and that `tasks/` is not visible; otherwise it stops.
- **Separate configuration.** In the private home OpenCode finds neither your configuration
  nor your MCP servers: the script creates one for each run.
- **Protected tasks.** After each run the script compares the checksums of `tasks/` with
  the initial ones and stops if anything has changed.
- **Timeout.** When time runs out the script ends the agent and every process it started.
- **API key.** With Unsloth Studio it is not written to disk, but it is in the agent's
  environment: commands started by the model can read it. Ollama needs no key.

> [!WARNING]
> The sandbox has two limits. The final check (`check.sh`) runs the code written by the
> model outside the sandbox, with your user's permissions. And with `SANDBOX=0` the agent
> runs unprotected: only OpenCode's permissions remain, which shell commands get around.

## Troubleshooting

| Symptom | What to do |
|---|---|
| `unsloth is not reachable` or `ollama is not reachable` | The model server is not running, or `UNSLOTH_URL` or `OLLAMA_URL` points to the wrong address |
| Error 401 | With Unsloth Studio: the API key is wrong or revoked |
| `download failed, skipping` | Check disk space and connection, then run again. Completed downloads are not repeated. With Ollama, try `ollama pull <tag>` to see the reason |
| `load failed, skipping` | Nearly always memory: close other applications and run only that model again, or choose a smaller quant in the model list |
| `sandbox self-test failed` | On Linux install `bubblewrap`. Otherwise `python3` or `git` do not work inside the sandbox, usually because they are installed in your home directory (with pyenv, for example): use the system ones. As a fallback, `SANDBOX=0` |
| `no model selected` or `unknown task` | The name passed does not match the model list or a folder in `tasks/` |
| Every run fails within seconds | Look at the `.err` file next to the `.jsonl`: usually OpenCode is not installed or not in the `PATH` |
| `errors` greater than 0 in `results.csv` | Look for the error text in the `.jsonl` log. Often the context ran out: run that model again with a higher `CTX` |
| The machine slows down a lot or uses swap | Stop with Ctrl+C and run the short tasks again with `CTX=32768`. For `sheet` that context is not enough: it needs more free memory |
| `tasks/ was modified by this run: aborting` | A model altered the task files: restore them with `git checkout -- tasks` and discard that run |

## Repository layout

```
bench.sh             The benchmark script
models.conf          The list of models for Unsloth Studio
models-ollama.conf   The list of models for Ollama
tasks/               One task per folder: prompt.txt, seed/, check.sh
RESULTS.md           The reference results
RESULTS-ollama.md    The results obtained with Ollama
docs/qwen4/          An explainer page on Qwen4, to open in a browser
results/             The results of your own runs (excluded from git)
LICENSE              The MIT license
```

## License

Released under the [MIT License](LICENSE).
