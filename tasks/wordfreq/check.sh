#!/usr/bin/env bash
set -e
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
printf 'The cat and the dog.\nThe CAT sat; a dog ran!\nBob%ss cat, bob.\n' "'" > "$t/in.txt"
printf 'cat 3\nthe 3\nbob 2\n' > "$t/exp3"
printf 'cat 3\nthe 3\nbob 2\ndog 2\na 1\nand 1\nran 1\ns 1\nsat 1\n' > "$t/expall"
python3 wordfreq.py -n 3 "$t/in.txt" | diff - "$t/exp3"
python3 wordfreq.py "$t/in.txt" | diff - "$t/expall"
set +e; python3 wordfreq.py "$t/missing.txt" > "$t/out" 2> "$t/err"; rc=$?; set -e
[ "$rc" -eq 2 ] && [ -s "$t/err" ] && [ ! -s "$t/out" ]
