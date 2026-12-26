#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/eco_pass.XXXXXX")
trap 'rm -rf "$work"' EXIT
export TMPDIR="$work" LIB="$PWD/lib"
bash cosim/build_cosim.sh 1024 10 26 "$work/train" test/application/single_pass.c
for task in voice image; do
    (cd test/application && HDC_RESULT="$work/$task.bin" SIM_CYCLES="$work/$task.time" "$work/train" "$task")
    cmp "$work/$task.bin" "eval/board/ecoflex_v05_board/ref_result_$task.bin"
    echo "$task: all class vectors match, run and total cycles: $(cat "$work/$task.time")"
done
