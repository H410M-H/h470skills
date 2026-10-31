#!/data/data/com.termux/files/usr/bin/env bash
# Ralph Wiggum - Autonomous Iterative AI Coding Loop for Antigravity (agy)
# Usage: ./ralph.sh [--tool agy|amp|claude] [--model <model>] [--effort <effort>] [--foreground] [max_iterations]

set -e

TOOL="agy"
MAX_ITERATIONS=10
MODEL=""
EFFORT=""
RUN_FOREGROUND=false

# ── Argument Parsing ─────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case $1 in
    --tool)
      TOOL="$2"
      shift 2
      ;;
    --tool=*)
      TOOL="${1#*=}"
      shift
      ;;
    --model)
      MODEL="$2"
      shift 2
      ;;
    --model=*)
      MODEL="${1#*=}"
      shift
      ;;
    --effort)
      EFFORT="$2"
      shift 2
      ;;
    --effort=*)
      EFFORT="${1#*=}"
      shift
      ;;
    --foreground|--no-screen)
      RUN_FOREGROUND=true
      shift
      ;;
    -h|--help)
      echo "Ralph Loop for Antigravity (agy)"
      echo "Usage: $0 [options] [max_iterations]"
      echo ""
      echo "Options:"
      echo "  --tool <agy|amp|claude>   AI tool to run (default: agy)"
      echo "  --model <name>            Model for agy (e.g. gemini-3-flash)"
      echo "  --effort <low|medium|high> Reasoning effort for agy"
      echo "  --foreground              Run directly in terminal (default inside screen/tmux)"
      echo "  -h, --help                Show this help message"
      exit 0
      ;;
    *)
      if [[ "$1" =~ ^[0-9]+$ ]]; then
        MAX_ITERATIONS="$1"
      fi
      shift
      ;;
  esac
done

# Validate tool choice
if [[ "$TOOL" != "agy" && "$TOOL" != "amp" && "$TOOL" != "claude" ]]; then
  echo "❌ Error: Invalid tool '$TOOL'. Must be 'agy', 'amp', or 'claude'."
  exit 1
fi

# ── Detach Handling (screen or tmux) ──────────────────────────────────────────
if [[ "$RUN_FOREGROUND" == false && -z "$STY" && -z "$TMUX" ]]; then
  SCREEN_NAME="ralph"
  LOG_FILE="$(pwd)/ralph-run.log"

  if command -v screen >/dev/null 2>&1; then
    if screen -list | grep -q "\.${SCREEN_NAME}[[:space:]]"; then
      echo "⚠️  A Ralph screen session is already running."
      echo "   Attach: screen -r ${SCREEN_NAME}"
      echo "   Kill:   screen -S ${SCREEN_NAME} -X quit"
      exit 1
    fi
    echo "🚀 Starting Ralph in detached screen session '${SCREEN_NAME}'..."
    echo "   Attach anytime: screen -r ${SCREEN_NAME}"
    echo "   Log output:     tail -f ${LOG_FILE}"
    screen -dmS "${SCREEN_NAME}" bash -c "\"$0\" --foreground $* 2>&1 | tee -a \"${LOG_FILE}\""
    exit 0
  elif command -v tmux >/dev/null 2>&1; then
    if tmux has-session -t "${SCREEN_NAME}" 2>/dev/null; then
      echo "⚠️  A Ralph tmux session is already running."
      echo "   Attach: tmux attach -t ${SCREEN_NAME}"
      echo "   Kill:   tmux kill-session -t ${SCREEN_NAME}"
      exit 1
    fi
    echo "🚀 Starting Ralph in detached tmux session '${SCREEN_NAME}'..."
    echo "   Attach anytime: tmux attach -t ${SCREEN_NAME}"
    echo "   Log output:     tail -f ${LOG_FILE}"
    tmux new-session -d -s "${SCREEN_NAME}" "\"$0\" --foreground $* 2>&1 | tee -a \"${LOG_FILE}\""
    exit 0
  fi
  # Fallback to foreground if neither screen nor tmux is available
fi

# ── Paths & Setup ─────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE_DIR="$(pwd)"
PRD_FILE="$WORKSPACE_DIR/prd.json"
PROGRESS_FILE="$WORKSPACE_DIR/progress.txt"
ARCHIVE_DIR="$WORKSPACE_DIR/archive"
LAST_BRANCH_FILE="$WORKSPACE_DIR/.last-branch"

# Choose prompt file
if [[ "$TOOL" == "agy" ]]; then
  PROMPT_FILE="$SKILL_ROOT/templates/agy-prompt.md"
  if [ ! -f "$PROMPT_FILE" ]; then
    PROMPT_FILE="$WORKSPACE_DIR/agy-prompt.md"
  fi
elif [[ "$TOOL" == "claude" ]]; then
  PROMPT_FILE="$WORKSPACE_DIR/CLAUDE.md"
else
  PROMPT_FILE="$WORKSPACE_DIR/prompt.md"
fi

if [ ! -f "$PROMPT_FILE" ]; then
  echo "❌ Error: Prompt template not found at $PROMPT_FILE"
  exit 1
fi

if [ ! -f "$PRD_FILE" ]; then
  echo "❌ Error: prd.json not found in $WORKSPACE_DIR"
  echo "💡 Create one by copying $SKILL_ROOT/templates/prd.json.example to prd.json"
  exit 1
fi

# JSON parser helper (jq with python3 / node fallback)
read_json_field() {
  local file="$1"
  local field="$2"
  if command -v jq >/dev/null 2>&1; then
    jq -r "$field // empty" "$file" 2>/dev/null || echo ""
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c "import json, sys; d=json.load(open('$file')); print(d.get('$field'.replace('.',''), ''))" 2>/dev/null || echo ""
  elif command -v node >/dev/null 2>&1; then
    node -e "try { const d = require('./$file'); console.log(d['$field'.replace('.','')] || ''); } catch(e){}" 2>/dev/null || echo ""
  else
    grep -o "\"$field\":[[:space:]]*\"[^\"]*\"" "$file" | head -1 | cut -d'"' -f4 || echo ""
  fi
}

# ── Archive Previous Run on Branch Change ─────────────────────────────────────
CURRENT_BRANCH=$(read_json_field "$PRD_FILE" "branchName")
if [ -f "$LAST_BRANCH_FILE" ] && [ -n "$CURRENT_BRANCH" ]; then
  LAST_BRANCH=$(cat "$LAST_BRANCH_FILE" 2>/dev/null || echo "")
  if [ -n "$LAST_BRANCH" ] && [ "$CURRENT_BRANCH" != "$LAST_BRANCH" ]; then
    DATE=$(date +%Y-%m-%d_%H%M%S)
    FOLDER_NAME=$(echo "$LAST_BRANCH" | sed 's|^ralph/||' | tr '/' '_')
    ARCHIVE_FOLDER="$ARCHIVE_DIR/${DATE}-${FOLDER_NAME}"

    echo "📦 Archiving completed run for: $LAST_BRANCH"
    mkdir -p "$ARCHIVE_FOLDER"
    [ -f "$PRD_FILE" ] && cp "$PRD_FILE" "$ARCHIVE_FOLDER/"
    [ -f "$PROGRESS_FILE" ] && cp "$PROGRESS_FILE" "$ARCHIVE_FOLDER/"
    echo "   Archived to: $ARCHIVE_FOLDER"

    # Reset progress file
    echo "# Ralph Progress Log" > "$PROGRESS_FILE"
    echo "Started: $(date)" >> "$PROGRESS_FILE"
    echo "---" >> "$PROGRESS_FILE"
  fi
fi

if [ -n "$CURRENT_BRANCH" ]; then
  echo "$CURRENT_BRANCH" > "$LAST_BRANCH_FILE"
fi

# Ensure progress file exists
if [ ! -f "$PROGRESS_FILE" ]; then
  echo "# Ralph Progress Log" > "$PROGRESS_FILE"
  echo "Started: $(date)" >> "$PROGRESS_FILE"
  echo "---" >> "$PROGRESS_FILE"
fi

# ── Loop Execution ────────────────────────────────────────────────────────────
echo "==============================================================="
echo "  Ralph Autonomous Loop for Antigravity"
echo "  Tool: $TOOL | Max Iterations: $MAX_ITERATIONS"
echo "  Workspace: $WORKSPACE_DIR"
[ -n "$MODEL" ] && echo "  Model: $MODEL"
[ -n "$EFFORT" ] && echo "  Effort: $EFFORT"
echo "==============================================================="

for i in $(seq 1 "$MAX_ITERATIONS"); do
  echo ""
  echo "---------------------------------------------------------------"
  echo "  ▶ Ralph Iteration $i of $MAX_ITERATIONS ($TOOL)"
  echo "  Timestamp: $(date)"
  echo "---------------------------------------------------------------"

  OUTPUT=""
  if [[ "$TOOL" == "agy" ]]; then
    CMD=(agy --dangerously-skip-permissions --print)
    [ -n "$MODEL" ] && CMD+=(--model "$MODEL")
    [ -n "$EFFORT" ] && CMD+=(--effort "$EFFORT")

    # Run agy non-interactively with prompt passed via stdin
    OUTPUT=$("${CMD[@]}" < "$PROMPT_FILE" 2>&1 | tee /dev/stderr) || true

  elif [[ "$TOOL" == "amp" ]]; then
    OUTPUT=$(cat "$PROMPT_FILE" | amp --dangerously-allow-all 2>&1 | tee /dev/stderr) || true

  elif [[ "$TOOL" == "claude" ]]; then
    OUTPUT=$(claude --dangerously-skip-permissions --print < "$PROMPT_FILE" 2>&1 | tee /dev/stderr) || true
  fi

  # Check for completion promise
  if echo "$OUTPUT" | grep -q "<promise>COMPLETE</promise>"; then
    echo ""
    echo "🎉 ==========================================================="
    echo "  Ralph successfully completed all stories!"
    echo "  Finished at iteration $i of $MAX_ITERATIONS"
    echo "============================================================="
    exit 0
  fi

  echo "✔ Iteration $i finished. Cooling down before next iteration..."
  sleep 3
done

echo ""
echo "⚠️  Ralph reached maximum iterations ($MAX_ITERATIONS) without full completion."
echo "   Inspect $PROGRESS_FILE and $PRD_FILE for remaining stories."
exit 1
