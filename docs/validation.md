# Release validation

## Environment

Local validation on 2026-12-09 used Windows 11 build 26300, a Core i5-13450HX with 16 logical processors, about 7.7 GiB usable RAM, Gleam 1.19.2 and Erlang/OTP 29.1.2. The benchmarks limit the VM to two schedulers. GitHub Actions re-runs the validation on Ubuntu 24.04; exact figures vary with the worker.

## Correctness

Gleeunit ran 12 tests. One test compares all 254 withdrawal subsets across groups of one through seven voters against an independent majority inequality. Tests include nonvoters, incomplete membership, conflicting terms, leader ambiguity, already-offline members, duplicate keys, malformed/deep/oversized input, inconsistent history and freshness boundaries. Five separate OS-process integration tests exercise the exact exported escript and exit codes, including interrupted input and a mixed result across queues.

OTP Cover reported 95/95 covered executable lines across the voting model, input decoder and result renderer. It also reported 14/17 in the entry module and 21/33 in the native I/O boundary. The 85% gate applies to the declared critical modules. Line coverage does not measure every branch.

## Measurements

Run `gleam export escript` and `python3 scripts/bench.py` from the root. The fixture contains 1,000 queues with three voters each, occupying 279,939 bytes. Each of nine samples launches a fresh VM, evaluates one withdrawal, writes the full result to a pipe and checks the output. Nine version queries measure startup separately.

The local run measured median startup 0.1892 s (p95 0.3097 s) and median full command 0.2062 s (p95 0.2276 s), or 4,849 queues/s at the median. CPU and peak resident memory are collected with GNU time on Linux. This Windows run measured wall time only.

These are first-release baselines. No optimization speedup or production capacity is claimed. See the budgets and recovery expectations in [the design](design.md).

## Security and remaining work

The build and formatting checks passed locally. The Hex release API reported zero published advisories and no retirements for all three locked packages at audit time. All archive SHA-256 values matched the manifest and Hex release metadata. Source review covered input bounds, privacy, lifecycle, external calls and CI permissions.

The Docker build and live three-node capture run in the Linux integration job. Only RabbitMQ quorum queues are included. Snapshots are unsigned and collection is sequential. A collector can omit queues or supply untrue voting evidence. The next pilot should check the tool against real change records.
