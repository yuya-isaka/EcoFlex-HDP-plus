"""Write sample_time.csv to stdout from the recorded board benchmark medians."""

import csv
from decimal import Decimal
from pathlib import Path
import sys


TAGS = {
    "ecoflex_v05_d256_cw16_m1024/2 cache": 256,
    "ecoflex_v05_d512_cw16_m1024/2 cache": 512,
    "ecoflex_v05_cw16_m1024/2 cache": 1024,
}

# CPU input, transfer and HPU, CPU result, independently measured total.
PHASES = {
    "Encoding": (("enc_prog", "enc_prep"), ("enc_run",), (), "enc_total"),
    "Learning": (
        ("train_sort", "train_prog", "train_prep"),
        ("train_run", "train_load", "train_bundle", "train_restore"),
        ("train_read",), "train_total",
    ),
    "Inference": (("infer_prog", "infer_prep"), ("infer_run",), ("infer_search",), "infer_total"),
}


def sample_times(rows):
    medians = {}
    for row in rows:
        if row["tag"] not in TAGS:
            continue
        key = TAGS[row["tag"]], row["task"], row["quantity"]
        if key in medians:
            raise ValueError(f"Duplicate measurement: {key}")
        if row["batch"] != "4096":
            raise ValueError(f"Unexpected batch size for {key}")
        medians[key] = Decimal(row["median"])

    for bits in TAGS.values():
        for task in ("cardio", "emg", "ucihar"):
            for phase, (before, transfer, after, total) in PHASES.items():
                parts = [sum(medians[bits, task, q] for q in group)
                         for group in (before, transfer, after)]
                times = parts + [medians[bits, task, total]]
                yield [task, bits, phase] + [f"{value:.4f}" for value in times]


if __name__ == "__main__":
    source = Path(__file__).resolve().parents[1] / "results/v05b_bench.csv"
    with source.open(newline="") as f:
        rows = list(sample_times(csv.DictReader(f)))
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(["dataset", "bits", "phase", "cpu_input_us", "transfer_hpu_us",
                     "cpu_result_us", "total_us"])
    writer.writerows(rows)
