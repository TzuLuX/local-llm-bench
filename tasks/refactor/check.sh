#!/usr/bin/env bash
set -e
cp "$1/seed/test_reports.py" test_reports.py
python3 -m unittest -q test_reports
python3 -c 'import durations; assert durations.parse_duration("1h30m") == 5400'
if grep -l "def parse_duration" report_a.py report_b.py report_c.py; then exit 1; fi
