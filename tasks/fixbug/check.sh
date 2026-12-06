#!/usr/bin/env bash
set -e
cp "$1/seed/test_intervals.py" test_intervals.py   # original tests, in case they were edited
python3 -m unittest -q test_intervals
