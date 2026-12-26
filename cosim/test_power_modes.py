"""Exercise the board power loads against the RTL with a small two-class dataset."""

import os
from pathlib import Path
import struct
import subprocess
import tempfile


def test_power_modes():
    here = Path(__file__).resolve().parent
    lib = here.parent / "eval/board/ecoflex_power_board"
    with tempfile.TemporaryDirectory() as work:
        binary = Path(work) / "hdc_power"
        subprocess.run(
            ["bash", here / "build_cosim.sh", "256", "10", "16", binary, lib / "hdc_power.c"],
            env=dict(os.environ, TMPDIR=work, LIB=str(lib)), check=True,
        )
        data = Path(work) / "two_classes.bin"
        with data.open("wb") as f:
            f.write(struct.pack("<8s6I32s", b"HDCDATA1", 3, 0, 8, 2, 6, 4, b"tiny"))
            for count in (6, 4):
                f.write(bytes([0, 1]) * (count // 2))
                f.write(bytes([0, 0, 0, 6, 6, 6]) * (count // 2))

        for mode, samples in (("hw", 10), ("hw-learn", 6), ("hw-infer", 4)):
            run = subprocess.run([binary, mode, "0.2", data], capture_output=True,
                                 text=True, timeout=30, check=True)
            if mode != "hw":
                assert f"READY {mode}" in run.stderr.splitlines()
            line = next(s for s in run.stdout.splitlines() if s.startswith("POWER "))
            print(line)
            assert line.startswith(f"POWER {mode} tiny ")
            fields = dict(pair.split("=") for pair in line.split()[3:])
            assert fields["check"] == "ok"
            assert int(fields["passes"]) > 0
            assert int(fields["samples"]) == samples * int(fields["passes"])
            assert ("learn_us" in fields) == (mode != "hw-infer")
            assert ("infer_us" in fields) == (mode != "hw-learn")
            if mode == "hw-learn":
                assert "accuracy" not in fields
            else:
                assert fields["accuracy"] == "100.00"


if __name__ == "__main__":
    test_power_modes()
