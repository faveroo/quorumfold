"""Measure cold escript evaluations. GNU time adds CPU and peak RSS on Linux."""
import json
import math
import os
from pathlib import Path
import platform
import statistics
import subprocess
import tempfile
import time

source = json.loads(Path("examples/snapshot.json").read_text(encoding="utf-8"))
queue = source["queues"][0]
source["queues"] = [{**queue, "name": f"queue-{i}"} for i in range(1000)]
with tempfile.TemporaryDirectory() as tmp:
    fixture = Path(tmp, "snapshot.json")
    fixture.write_text(json.dumps(source, separators=(",", ":")), encoding="utf-8")
    env = {**os.environ, "ERL_FLAGS": "+S 2:2"}
    def measure(arguments):
        times, cpu, memory = [], [], []
        for _ in range(9):
            command = ["escript", "quorumfold", *arguments]
            report = Path(tmp, "usage")
            if platform.system() == "Linux":
                command = ["/usr/bin/time", "-f", "%U %S %M", "-o", str(report), *command]
            start = time.perf_counter()
            result = subprocess.run(command, env=env, stdout=subprocess.PIPE, check=True)
            times.append(time.perf_counter() - start)
            if arguments[0] == "at":
                assert len(json.loads(result.stdout)["queues"]) == 1000
            if report.exists():
                user, system, kib = map(float, report.read_text().split())
                cpu.append(user + system)
                memory.append(kib / 1024)
        p95 = sorted(times)[math.ceil(len(times)*.95)-1]
        print(f"{arguments[0]}: n=9; median {statistics.median(times):.4f}s; p95 {p95:.4f}s")
        if arguments[0] == "at":
            print(f"throughput at median {1000/statistics.median(times):.1f} queues/s")
        if cpu:
            print(f"max process CPU {max(cpu):.3f}s; peak RSS {max(memory):.2f} MiB")
    print(platform.platform(), "two BEAM schedulers;", fixture.stat().st_size, "input bytes")
    measure(["--version"])
    measure(["at", "1700000000", str(fixture), "rabbit@b"])
