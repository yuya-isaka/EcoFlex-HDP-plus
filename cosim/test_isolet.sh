#!/bin/bash
# Compare both instruction sources with the recorded 26 class vectors.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/eco_isolet.XXXXXX")
trap 'rm -rf "$work"' EXIT
export TMPDIR="$work"
unset HDC_HOLD
voice=$PWD/test/application/Voice
for variant in application ecoflex_v05_board ecoflex_power_board; do
    if [ "$variant" = application ]; then
        src=$voice
        lib=$PWD/lib
        ref=eval/board/ecoflex_v05_board/ref_result_voice.bin
    else
        src=$PWD/eval/board/$variant
        lib=$src
        ref=$src/ref_result_voice.bin
    fi
    for mode in legacy seq; do
        flags=""
        if [ "$mode" = seq ]; then flags=-DHDC_SEQ; fi
        exe=$work/$variant-$mode
        LIB="$lib" XFLAGS="$flags" bash cosim/build_cosim.sh 1024 10 26 "$exe" "$src/isolet_hdc.c"
        (cd "$voice" && HDC_RESULT="$exe.bin" "$exe")
        cmp "$exe.bin" "$ref"
        echo "ISOLET $variant $mode: all class vectors match the board"
    done
done
