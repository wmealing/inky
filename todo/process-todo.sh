#!/bin/bash
# Work through ~/inky-work/todo.md with Claude Code, one line at a time.
#
# Each line is filled into prompt-todo.txt (next to this script) and run
# headless with `claude -p` in ~/inky-work. Claude reads inky's code
# (~/inky) and logs, and writes what it found to
# ~/inky-work/todo-results/<timestamp>.md. It may not edit ~/inky: that is
# the copy `make deploy` rsyncs over, with no git, so a fix made there
# would be lost. A proposed fix comes back as a patch in the results file.
#
# An item leaves the queue only once Claude has finished it. If a run
# fails (not logged in, a crash) the item goes back on top and the queue
# stops, so a broken setup doesn't eat every item. Blank lines and ticked
# items ("- [x] ...") are dropped. Only one run at a time (flock).
#
# Settings (environment):
#   TODO_FILE     the queue            (default ~/inky-work/todo.md)
#   WORK_DIR      where Claude works   (default ~/inky-work)
#   PROMPT_FILE   the prompt template  (default prompt-todo.txt beside this)
#   CLAUDE_FLAGS  replaces the permission flags below, e.g. to let it run
#                 more commands

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)
WORK_DIR=${WORK_DIR:-$HOME/inky-work}
TODO_FILE=${TODO_FILE:-$WORK_DIR/todo.md}
PROMPT_FILE=${PROMPT_FILE:-$SCRIPT_DIR/prompt-todo.txt}
RESULTS_DIR=$WORK_DIR/todo-results
LOG_DIR=$WORK_DIR/todo-log

# Unattended, so nothing can be approved by hand, and anything not allowed
# here is refused. Claude's own tools work inside its directories:
# ~/inky-work (where it runs, and may write), ~/inky (the source, read
# only) and ~/conversations. ~/inky/config holds the real sys.config (the
# bot token) and bot.config, so those are refused by name. An Edit(path)
# rule covers every file-editing tool (Claude Code rejects Write(path) as a
# deny rule, saying so at the top of its output). No general file
# commands (cat, grep...): they would read past all of that. journalctl is
# for the logs.
DEFAULT_FLAGS=(
    --permission-mode acceptEdits
    --add-dir "$HOME/inky" "$HOME/conversations"
    --disallowedTools
        "Edit(~/inky/**)"
        "Read(~/inky/config/sys.config)" "Read(~/inky/config/bot.config)"
        "Read(~/inky/config/vm.args)"
    --allowedTools
        "Bash(journalctl:*)" "Bash(systemctl --user status:*)"
        "Bash(ls:*)" "Bash(wc:*)" "Bash(date:*)"
)
if [[ -n "${CLAUDE_FLAGS:-}" ]]; then
    read -r -a FLAGS <<< "$CLAUDE_FLAGS"
else
    FLAGS=("${DEFAULT_FLAGS[@]}")
fi

command -v claude >/dev/null || { echo "Error: claude (Claude Code) is not on PATH" >&2; exit 1; }
[[ -f "$TODO_FILE" ]] || { echo "Error: queue '$TODO_FILE' not found" >&2; exit 1; }
[[ -f "$PROMPT_FILE" ]] || { echo "Error: prompt template '$PROMPT_FILE' not found" >&2; exit 1; }

mkdir -p "$RESULTS_DIR" "$LOG_DIR"
exec 9> "$WORK_DIR/.todo.lock"
flock -n 9 || { echo "Another run is already working through the queue." >&2; exit 0; }

PROMPT_TEMPLATE=$(< "$PROMPT_FILE")

# The first line of the queue, and the rest of it.
first_line() { head -n 1 "$TODO_FILE"; }
drop_first() { tail -n +2 "$TODO_FILE" > "$TODO_FILE.tmp" && mv "$TODO_FILE.tmp" "$TODO_FILE"; }

while [[ -s "$TODO_FILE" ]]; do
    line=$(first_line)
    item=${line#"${line%%[![:space:]]*}"}      # trim leading space
    if [[ -z "$item" || "$item" == "- [x]"* || "$item" == "- [X]"* ]]; then
        drop_first
        continue
    fi

    TIMESTAMP=$(date +%Y-%m-%d-%H-%M-%S)
    # Each item gets its own result and log files, even two in one second.
    while [[ -e "$LOG_DIR/$TIMESTAMP.log" ]]; do
        sleep 1
        TIMESTAMP=$(date +%Y-%m-%d-%H-%M-%S)
    done
    # Quoted replacements: with patsub_replacement on (bash 5.2+), an
    # unquoted "&" in the item would be replaced by the matched text.
    prompt=${PROMPT_TEMPLATE//__LINE__/"$item"}
    prompt=${prompt//__TIMESTAMP__/"$TIMESTAMP"}

    echo "--- $TIMESTAMP: $item"
    # stdin from /dev/null: the prompt is an argument, and `claude -p` with a
    # stdin that isn't a terminal (todo_runner's port) waits 3s for piped
    # input, then warns "no stdin data received".
    if (cd "$WORK_DIR" && claude -p "$prompt" "${FLAGS[@]}" < /dev/null) > "$LOG_DIR/$TIMESTAMP.log" 2>&1; then
        drop_first
        echo "    done: $RESULTS_DIR/$TIMESTAMP.md (log $LOG_DIR/$TIMESTAMP.log)"
    else
        echo "    FAILED, left at the top of the queue; see $LOG_DIR/$TIMESTAMP.log" >&2
        exit 1
    fi
done

echo "Queue empty."
