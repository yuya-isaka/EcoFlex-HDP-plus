#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/eco_tasks.XXXXXX")
trap 'rm -rf "$work"' EXIT
export TMPDIR="$work" LIB="$PWD/lib"
for bits in 256 512 1024; do
    bash cosim/build_cosim.sh "$bits" 10 16 "$work/test" cosim/test_task_switch.c
    "$work/test"
    STALL=30 OSTALL=30 STALLCOM=1 "$work/test"
done
