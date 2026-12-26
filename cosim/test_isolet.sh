#!/bin/bash
# Compare both instruction sources with the recorded 26 class vectors.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/eco_isolet.XXXXXX")
trap 'rm -rf "$work"' EXIT
export TMPDIR="$work" LIB="$PWD/lib"
voice=$PWD/test/application/Voice
for mode in legacy seq; do
    flags=""
    if [ "$mode" = seq ]; then flags=-DHDC_SEQ; fi
    XFLAGS="$flags" bash cosim/build_cosim.sh 1024 10 26 "$work/$mode" "$voice/isolet_hdc.c"
    (cd "$voice" && HDC_RESULT="$work/$mode.bin" "$work/$mode")
    cmp "$work/$mode.bin" eval/board/ecoflex_v05_board/ref_result_voice.bin
    echo "ISOLET $mode: all class vectors match the board"
done
