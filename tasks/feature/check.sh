#!/usr/bin/env bash
set -e
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export TODO_FILE="$t/todo.json"
[ "$(python3 todo.py add 'Buy milk' --priority high)" = "added 1" ]
[ "$(python3 todo.py add 'Call mum')" = "added 2" ]
[ "$(python3 todo.py done 2)" = "done 2" ]
python3 todo.py list | diff - <(printf '[ ] 1 (high) Buy milk\n[x] 2 (medium) Call mum\n')
python3 todo.py stats | diff - <(printf 'total: 2\ndone: 1\npending: 1\n')
if python3 todo.py add 'Nope' --priority urgent >/dev/null 2>&1; then exit 1; fi
echo '[{"id": 1, "title": "Old task", "done": false}]' > "$t/old.json"
[ "$(python3 todo.py --file "$t/old.json" list)" = "[ ] 1 (medium) Old task" ]
[ "$(python3 todo.py --file "$t/old.json" stats | head -1)" = "total: 1" ]
