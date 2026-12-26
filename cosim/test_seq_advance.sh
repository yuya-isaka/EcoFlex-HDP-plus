#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/eco_adv.XXXXXX")
trap 'rm -rf "$work"' EXIT
export TMPDIR="$work" LIB="$PWD/lib"
bash cosim/build_cosim.sh 1024 10 16 "$work/test" cosim/test_seq_advance.c
for delay in 0 56 58 60 100; do
    INPUT_DELAY=$delay "$work/test"
    INPUT_DELAY=$delay STALL=40 OSTALL=35 "$work/test"
done
