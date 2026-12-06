#!/usr/bin/env bash
# Agentic coding benchmark: local models served by Unsloth Studio or Ollama, driven by OpenCode.
# Needs bash, curl, jq, python3, git and opencode, plus bubblewrap (bwrap) on Linux.
# Runs on Linux and macOS.
#
#   UNSLOTH_API_KEY=sk-unsloth-... ./bench.sh [model name ...]
#   BACKEND=ollama ./bench.sh [model name or installed tag ...]
#
# The models are listed in models.conf (models-ollama.conf with Ollama); with no names, all
# of them are tested.
#
# BACKEND          unsloth (default) or ollama
# UNSLOTH_API_KEY  Unsloth Studio > Settings > API (required with unsloth)
# UNSLOTH_URL      default http://127.0.0.1:8888
# OLLAMA_URL       default http://127.0.0.1:11434
# RUNS             repetitions per task (default 3)
# CTX              context length (default 65536)
# TIMEOUT          seconds allowed per run (default 1800)
# TASKS            task names to run, space separated (default: every folder in tasks/)
# MODELS_FILE      model list (default models.conf or models-ollama.conf next to this script)
# SANDBOX          0 runs the agent without the kernel sandbox (default 1)
set -u
VERSION=0.1.1
echo "Local LLM Bench $VERSION"
cd "$(dirname "$0")" || exit 1
ROOT=$(pwd -P)
BACKEND=${BACKEND:-unsloth}
RUNS=${RUNS:-3} CTX=${CTX:-65536} TIMEOUT=${TIMEOUT:-1800} SANDBOX=${SANDBOX:-1}
case $BACKEND in
  unsloth)
    : "${UNSLOTH_API_KEY:?set UNSLOTH_API_KEY (Unsloth Studio > Settings > API)}"
    BENCH_URL=${UNSLOTH_URL:-http://127.0.0.1:8888} BENCH_KEY=$UNSLOTH_API_KEY
    MODELS_FILE=${MODELS_FILE:-$ROOT/models.conf} ;;
  ollama)
    BENCH_URL=${OLLAMA_URL:-http://127.0.0.1:11434} BENCH_KEY=ollama
    MODELS_FILE=${MODELS_FILE:-$ROOT/models-ollama.conf} ;;
  *) echo "BACKEND must be unsloth or ollama" >&2; exit 1 ;;
esac
TASKS=${TASKS:-$(ls "$ROOT/tasks")}
for task in $TASKS; do
  [ -f "$ROOT/tasks/$task/prompt.txt" ] || { echo "unknown task: $task" >&2; exit 1; }
done
# Resolved paths: the sandbox rules match real paths, not symbolic links.
REAL_HOME=$(cd ~ && pwd -P)
OPENCODE=$(command -v opencode) || { echo "opencode not found in PATH" >&2; exit 1; }
OPENCODE=$(python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$OPENCODE")
OPENCODE_DIR=$(dirname "$OPENCODE")

# Selected models: every line of the file, or only those given as arguments, by name or by
# repository/tag. With Ollama, an argument that contains ':' and is not in the file is taken
# as an installed tag and run with the model's own sampling, under a name derived from it.
MODELS=$(grep -v '^[[:space:]]*#' "$MODELS_FILE" | grep '|' | while IFS='|' read -r key repo rest; do
  [ $# -eq 0 ] || printf '%s\n' "$@" | grep -qxF -e "$key" -e "$repo" && echo "$key|$repo|$rest"
done)
if [ "$BACKEND" = ollama ]; then
  for arg in "$@"; do
    case $arg in *:*)
      echo "$MODELS" | cut -d'|' -f2 | grep -qxF "$arg" || MODELS="${MODELS:+$MODELS
}$(printf '%s' "$arg" | tr -c 'A-Za-z0-9._-' '-')|$arg|-|{}" ;;
    esac
  done
fi
[ -n "$MODELS" ] || { echo "no model selected: check the names against $MODELS_FILE" >&2; exit 1; }
TOTAL=$(( $(echo "$MODELS" | wc -l) * $(echo $TASKS | wc -w) * RUNS ))
DONE=0
OUT=$ROOT/results/$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"

tasks_state() { find "$ROOT/tasks" -type f -exec cksum {} + | sort | cksum; }
TASKS_STATE=$(tasks_state)

api() { # METHOD PATH [JSON]; API_TIMEOUT replaces the 30-minute limit of a call
  curl -sS --fail-with-body --max-time "${API_TIMEOUT:-1800}" -X "$1" "$BENCH_URL$2" \
    -H "Authorization: Bearer $BENCH_KEY" -H 'Content-Type: application/json' ${3:+-d "$3"}
}

SPEED_PROMPT='Write a long, detailed essay about the history of the bicycle.'

# --- Unsloth Studio ---------------------------------------------------------------------
# Sampling goes into every request: Studio overrides llama-server launch flags with the
# settings it has saved for each model, which differ from machine to machine.

unsloth_downloaded() { # repo quant
  [ "$(api GET "/api/hub/gguf-variants?repo_id=$1" | jq -r --arg q "$2" '.variants[] | select(.quant == $q) | .downloaded')" = true ]
}

unsloth_ensure_downloaded() { # repo quant
  unsloth_downloaded "$1" "$2" && return 0
  echo "  downloading $1:$2 (this can take a while)"
  api POST /api/hub/download "$(jq -nc --arg r "$1" --arg q "$2" '{repo_id: $r, gguf_variant: $q}')" >/dev/null || return 1
  while sleep 30; do
    case $(api GET "/api/hub/download-status?repo_id=$1&gguf_variant=$2" | jq -r .state) in
      complete) unsloth_downloaded "$1" "$2" && return 0 ;;
      running|queued|pending) ;;
      *) return 1 ;;
    esac
  done
}

unsloth_load() { # repo quant
  api POST /api/inference/load "$(jq -nc --arg r "$1" --arg q "$2" --argjson c "$CTX" \
    '{model_path: $r, gguf_variant: $q, max_seq_length: $c, disable_vision: true, ctx_checkpoints: 4, n_parallel: 1}')" >/dev/null
}

unsloth_gen_speed() { # repo sampling -> output tokens per second on a fixed 600-token generation
  local body secs
  body=$(jq -nc --arg m "$1" --argjson o "$2" --arg p "$SPEED_PROMPT" '$o + {model: $m, max_tokens: 600, messages: [{role: "user", content: $p}]}')
  secs=$(curl -sS --max-time 600 -o "$OUT/.speed.json" -w '%{time_total}' "$BENCH_URL/v1/chat/completions" \
    -H "Authorization: Bearer $BENCH_KEY" -H 'Content-Type: application/json' -d "$body") || { echo 0; return; }
  jq -r --arg s "$secs" '(.usage.completion_tokens // 0) / ($s | tonumber) * 10 | round / 10' "$OUT/.speed.json"
}

unsloth_memory_gb() { api GET /api/train/hardware | jq -r '.vram_used_gb'; }

unsloth_unload() { # repo
  api POST /api/inference/unload "$(jq -nc --arg r "$1" '{model_path: $r}')" >/dev/null
}

# --- Ollama -----------------------------------------------------------------------------
# Each model is served under an alias, bench-<key>, that fixes num_ctx and sampling. The
# alias shares the original's weights (nothing is copied), and OpenCode's /v1 requests,
# which cannot set num_ctx, then never reload the model with a different context.

ollama_alias() { printf 'bench-%s' "$1"; }

ollama_quant() { # tag
  api POST /api/show "$(jq -nc --arg m "$1" '{model: $m}')" 2>/dev/null | jq -r '.details.quantization_level // "?"'
}

ollama_ensure_downloaded() { # tag
  api POST /api/show "$(jq -nc --arg m "$1" '{model: $m}')" >/dev/null 2>&1 && return 0
  echo "  pulling $1 (this can take a while)"
  # The call returns when the download ends: give it a day, not the usual 30 minutes.
  API_TIMEOUT=86400 api POST /api/pull "$(jq -nc --arg m "$1" '{model: $m, stream: false}')" >/dev/null
}

ollama_load() { # key tag params-json
  local alias
  alias=$(ollama_alias "$1")
  api POST /api/create "$(jq -nc --arg a "$alias" --arg t "$2" --argjson c "$CTX" --argjson p "$3" \
    '{model: $a, from: $t, parameters: ($p + {num_ctx: $c}), stream: false}')" >/dev/null || return 1
  api POST /api/generate "$(jq -nc --arg a "$alias" '{model: $a, keep_alive: "2h"}')" >/dev/null
}

ollama_gen_speed() { # key -> output tokens per second (generation only) on a fixed 600-token generation
  api POST /api/chat "$(jq -nc --arg m "$(ollama_alias "$1")" --arg p "$SPEED_PROMPT" '{model: $m, stream: false,
      keep_alive: "2h", options: {num_predict: 600}, messages: [{role: "user", content: $p}]}')" 2>/dev/null \
    | jq -r 'if (.eval_duration // 0) > 0 then .eval_count / .eval_duration * 1e10 | round / 10 else 0 end' 2>/dev/null \
    || echo 0
}

ollama_memory_gb() { # key -> memory held by the model; "(gpu:N)" if part of it is not on the GPU
  local alias weights=0 file
  alias=$(ollama_alias "$1")
  # For some models (gemma4 among them) Ollama leaves the weights, mapped from the file, out
  # of the size it reports: 0.8 GB instead of 20. When the reported size is under half the
  # weights file, add the file back. (A correct size can be a little under the file, as
  # parts of it may stay unloaded: qwen3.8-coder reports 17.4 GB for an 18 GB file.)
  file=$(api POST /api/show "$(jq -nc --arg m "$alias" '{model: $m}')" 2>/dev/null | jq -r '.modelfile' | sed -n 's/^FROM //p' | head -1)
  [ -f "$file" ] && weights=$(wc -c < "$file" | tr -d ' ')
  api GET /api/ps | jq -r --arg m "$alias" --argjson w "$weights" '.models[] | select(.name | split(":")[0] == $m)
    | (if .size < $w / 2 then $w else 0 end) as $add
    | (.size + $add) as $s | (.size_vram + (if .size_vram > 0 then $add else 0 end)) as $v
    | ($s / 1e8 | round / 10 | tostring)
      + (if $v < $s then " (gpu:" + ($v / 1e8 | round / 10 | tostring) + ")" else "" end)'
}

ollama_unload() { # key
  local alias
  alias=$(ollama_alias "$1")
  api POST /api/generate "$(jq -nc --arg a "$alias" '{model: $a, keep_alive: 0}')" >/dev/null 2>&1
  api DELETE /api/delete "$(jq -nc --arg a "$alias" '{model: $a}')" >/dev/null 2>&1
}

# --- Backend dispatch -------------------------------------------------------------------

backend_check() {
  case $BACKEND in
    unsloth) api GET /api/train/hardware >/dev/null ;;
    ollama) api GET /api/version >/dev/null ;;
  esac
}
ensure_model() { # key repo quant
  case $BACKEND in unsloth) unsloth_ensure_downloaded "$2" "$3" ;; ollama) ollama_ensure_downloaded "$2" ;; esac
}
load_model() { # key repo quant sampling
  case $BACKEND in unsloth) unsloth_load "$2" "$3" ;; ollama) ollama_load "$1" "$2" "$4" ;; esac
}
served_name() { # key repo -> the model name OpenCode asks the server for
  case $BACKEND in unsloth) printf '%s' "$2" ;; ollama) ollama_alias "$1" ;; esac
}
gen_speed() { # key repo sampling
  case $BACKEND in unsloth) unsloth_gen_speed "$2" "$3" ;; ollama) ollama_gen_speed "$1" ;; esac
}
memory_gb() { # key
  case $BACKEND in unsloth) unsloth_memory_gb ;; ollama) ollama_memory_gb "$1" ;; esac
}
unload_model() { # key repo
  case $BACKEND in unsloth) unsloth_unload "$2" ;; ollama) ollama_unload "$1" ;; esac
}

# --- Runs -------------------------------------------------------------------------------

# Kernel sandbox for the agent: bubblewrap on Linux, Seatbelt on macOS. It costs no memory and
# also binds every command the model runs. Inside, the real home directory and this project
# (tasks/, other runs) cannot be read or written: the agent gets its run folder, a private home
# next to it and a clean environment. Replaces the calling process: call it from a subshell.
sandbox() { # RUN_DIR CMD...
  local w=$1 h=$1.home
  shift
  mkdir -p "$h" || exit 1
  set -- /usr/bin/env -i PATH="$PATH" HOME="$h" LANG="${LANG:-C}" TERM="${TERM:-dumb}" SHELL=/bin/bash \
    BENCH_URL="$BENCH_URL" BENCH_KEY="$BENCH_KEY" "$@"
  [ "$SANDBOX" = 0 ] && exec "$@"
  case $(uname) in
    Linux)
      [ ! -d "/run/user/$(id -u)" ] || set -- --tmpfs "/run/user/$(id -u)" "$@"
      exec bwrap --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --tmpfs "$REAL_HOME" --tmpfs "$ROOT" \
        --ro-bind "$OPENCODE_DIR" "$OPENCODE_DIR" --bind "$w" "$w" --bind "$h" "$h" \
        --unshare-all --share-net --die-with-parent --chdir "$w" "$@" ;;
    Darwin)
      exec sandbox-exec -p "(version 1)(allow default)
        (deny file-read* file-write* (subpath \"$REAL_HOME\") (subpath \"$ROOT\"))
        (allow file-read* file-write* (subpath \"$w\") (subpath \"$h\"))
        (allow file-read-metadata (literal \"$(dirname "$w")\"))
        (allow file-read* (subpath \"$OPENCODE_DIR\"))" "$@" ;;
    *) echo "no sandbox available on $(uname): set SANDBOX=0 to run without one" >&2; exit 1 ;;
  esac
}

kill_tree() { # PID: children first, so that nothing the model started outlives its run
  local child
  for child in $(pgrep -P "$1"); do kill_tree "$child"; done
  kill "$1" 2>/dev/null
}

with_timeout() { # SECONDS CMD...
  local t=$1 pid watchdog rc
  shift
  "$@" &
  pid=$!
  ( sleep "$t" & s=$!; trap 'kill $s 2>/dev/null; exit' TERM; wait $s; kill_tree "$pid" ) &
  watchdog=$!
  wait "$pid"; rc=$?
  kill "$watchdog" 2>/dev/null; wait "$watchdog" 2>/dev/null
  return $rc
}

sandbox_check() { # fails unless the tools a model needs work inside the sandbox and tasks/ is hidden
  ( mkdir -p "$OUT/.check" && cd "$OUT/.check" && sandbox "$OUT/.check" /bin/bash -c \
      'python3 -c "" && git --version > /dev/null && "$0" --version > /dev/null && ! ls "$1" > /dev/null 2>&1' \
      "$OPENCODE" "$ROOT/tasks" )
}

run_task() { # key served-name quant task run sampling
  local w="$OUT/$1/$4-$5" t0 secs pass=0 timed_out=0 stats score
  mkdir -p "$w"
  # Each run gets its own git repository: OpenCode takes the enclosing repository as the
  # project root, so without this a model could read and edit tasks/ and other runs' output.
  git init -q "$w" || return 1
  [ -d "$ROOT/tasks/$4/seed" ] && cp -R "$ROOT/tasks/$4/seed/." "$w/"
  # Self-contained OpenCode config: the key stays in the environment, and the private home the
  # sandbox gives the agent holds no global config.
  # The model options are sent with every request: the sampling with Unsloth, nothing with
  # Ollama, where sampling and context are already fixed in the alias.
  jq -n --arg m "$2" --argjson c "$CTX" --argjson o "$6" '{
    "$schema": "https://opencode.ai/config.json",
    permission: {external_directory: "deny"},
    provider: {bench: {name: "Local bench", npm: "@ai-sdk/openai-compatible",
      options: {baseURL: "{env:BENCH_URL}/v1", apiKey: "{env:BENCH_KEY}"},
      models: {($m): {name: $m, limit: {context: $c, output: 8192}, options: $o}}}}
  }' > "$w/opencode.json"
  t0=$(date +%s)
  ( cd "$w" && with_timeout "$TIMEOUT" sandbox "$w" \
      "$OPENCODE" --standalone run --auto --format json -m "bench/$2" "$(cat "$ROOT/tasks/$4/prompt.txt")" ) \
    > "$w.jsonl" 2> "$w.err"
  secs=$(( $(date +%s) - t0 ))
  rm -rf "$w.home"
  [ "$secs" -ge "$TIMEOUT" ] && timed_out=1
  ( cd "$w" && bash "$ROOT/tasks/$4/check.sh" "$ROOT/tasks/$4" ) > "$w.check" 2>&1 && pass=1
  # steps, tool calls, tool errors, output tokens, reasoning tokens, peak context tokens, provider errors
  stats=$(jq -s -r '[
      ([.[] | select(.type == "step_finish")] | length),
      ([.[] | select(.type == "tool_use")] | length),
      ([.[] | select(.type == "tool_use" and .part.state.status == "error")] | length),
      ([.[] | select(.type == "step_finish") | .part.tokens.output] | add // 0),
      ([.[] | select(.type == "step_finish") | .part.tokens.reasoning] | add // 0),
      ([.[] | select(.type == "step_finish") | .part.tokens | .input + .cache.read] | max // 0),
      ([.[] | select(.type == "error")] | length)
    ] | join(",")' "$w.jsonl" 2>/dev/null) || stats=0,0,0,0,0,0,1
  # A check may print "SCORE passed/total" for partial credit; otherwise the score is pass or fail.
  score=$(sed -n 's/^SCORE //p' "$w.check" | tail -n 1)
  echo "$1,$3,$4,$5,$pass,$secs,$timed_out,$stats,${score:-$pass/1}" >> "$OUT/results.csv"
  DONE=$((DONE + 1))
  printf '  [%s/%s] %-9s %-9s run %s: %s in %ss\n' "$DONE" "$TOTAL" "$1" "$4" "$5" "$([ $pass = 1 ] && echo PASS || echo FAIL)" "$secs"
  # A run must never touch the task definitions: stop rather than go on with altered seeds.
  if [ "$(tasks_state)" != "$TASKS_STATE" ]; then
    echo "tasks/ was modified by this run: aborting" >&2
    exit 1
  fi
}

backend_check || { echo "$BACKEND is not reachable at $BENCH_URL" >&2; rmdir "$OUT"; exit 1; }
if [ "$SANDBOX" = 0 ]; then
  echo "SANDBOX=0: the agent runs without the kernel sandbox" >&2
elif ! sandbox_check; then
  echo "sandbox self-test failed: inside the sandbox python3, git and opencode must work and tasks/" >&2
  echo "must be hidden. On Linux it needs bubblewrap (bwrap). SANDBOX=0 runs without the sandbox." >&2
  rm -rf "$OUT"
  exit 1
fi
rm -rf "$OUT/.check" "$OUT/.check.home"

# macOS: keep the machine awake for as long as this script runs.
[ "$(uname)" = Darwin ] && caffeinate -i -w $$ &

echo "model,quant,task,run,pass,seconds,timed_out,steps,tool_calls,tool_errors,out_tokens,reasoning_tokens,peak_ctx_tokens,errors,score" > "$OUT/results.csv"
echo "model,quant,ctx,gen_tokens_per_s,memory_gb" > "$OUT/models.csv"

echo "$MODELS" | while IFS='|' read -r key repo quant sampling; do
  echo "== $key ($repo)"
  ensure_model "$key" "$repo" "$quant" || { echo "  download failed, skipping"; continue; }
  [ "$quant" = - ] && quant=$(ollama_quant "$repo") # known only once the model is there
  load_model "$key" "$repo" "$quant" "$sampling" || { echo "  load failed, skipping"; unload_model "$key" "$repo"; continue; }
  speed=$(gen_speed "$key" "$repo" "$sampling")
  name=$(served_name "$key" "$repo")
  [ "$BACKEND" = ollama ] && sampling='{}'
  for task in $TASKS; do
    for run in $(seq 1 "$RUNS"); do run_task "$key" "$name" "$quant" "$task" "$run" "$sampling" < /dev/null; done
  done
  mem=$(memory_gb "$key")
  echo "$key,$quant,$CTX,$speed,$mem" >> "$OUT/models.csv"
  unload_model "$key" "$repo"
done

echo
echo "Summary ($OUT)"
awk -F, 'NR == FNR { if (FNR > 1) { tps[$1] = $4; mem[$1] = $5 } next }
  FNR > 1 { n[$1]++; p[$1] += $5; s[$1] += $6; te[$1] += $10; split($15, c, "/"); cp[$1] += c[1]; ct[$1] += c[2] }
  END { printf "%-10s %-8s %-8s %-10s %-11s %-9s %-8s\n", "model", "passed", "score", "avg_secs", "tool_errors", "gen_tok/s", "mem_GB"
        for (m in n) printf "%-10s %-8s %-8s %-10.0f %-11d %-9s %-8s\n", m, p[m] "/" n[m], cp[m] "/" ct[m], s[m] / n[m], te[m], tps[m], mem[m] }' \
  "$OUT/models.csv" "$OUT/results.csv"
