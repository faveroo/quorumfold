# Release validation

## Environment

Local validation on 2026-12-09 used Windows 11 build 26300, a Core i5-13450HX with 16 logical processors, about 7.7 GiB usable RAM, Gleam 1.19.2 and Erlang/OTP 29.1.2. The benchmarks limit the VM to two schedulers. GitHub Actions re-runs the validation on Ubuntu 24.04; exact figures vary with the worker.

## Correctness

Gleeunit ran 12 tests. One test compares all 254 withdrawal subsets across groups of one through seven voters against an independent majority inequality. Tests include nonvoters, incomplete membership, conflicting terms, leader ambiguity, already-offline members, duplicate keys, malformed/deep/oversized input, inconsistent history and freshness boundaries. Five separate OS-process integration tests exercise the exact exported escript and exit codes, including interrupted input and a mixed result across queues.

OTP Cover reported 95/95 covered executable lines across the voting model, input decoder and result renderer. It also reported 14/17 in the entry module and 21/33 in the native I/O boundary. The 85% gate applies to the declared critical modules. Line coverage does not measure every branch.

The POSIX capture suite exercises four more cases covering the byte ceiling, command deadline and exit, invalid inventories and ambiguous status JSON. Black-box checks run against both real process exit codes and a live RabbitMQ cluster. The final Linux image is exercised offline with its filesystem read-only and Linux capabilities dropped.

## Measurements

Run `gleam export escript` and `python3 scripts/bench.py` from the root. The fixture contains 1,000 queues with three voters each, occupying 279,939 bytes. Each of nine samples launches a fresh VM, evaluates one withdrawal, writes the full result to a pipe and checks the output. Nine version queries measure startup separately.

The local run measured median startup 0.1892 s (p95 0.3097 s) and median full command 0.2062 s (p95 0.2276 s), or 4,849 queues/s at the median. CPU and peak resident memory are collected with GNU time on Linux. This Windows run measured wall time only.

The Linux run measured median startup 0.1211 s (p95 0.1373 s). A full 1,000-queue review took median 0.1379 s (p95 0.1548 s), reaching 7,250 queues/s at the median, maximum CPU 0.190 s and peak RSS 61.44 MiB. These figures meet the declared workload budgets. [Ubuntu 24.04 job](https://github.com/faveroo/quorumfold/actions/runs/48444279732/job/148803698833)

These are first-release baselines. See the budgets and recovery expectations in [the design](design.md).

## Security and remaining work

The build and formatting checks passed locally. The Hex release API reported zero published advisories and no retirements for all three locked packages at audit time. All archive SHA-256 values matched the manifest and Hex release metadata. Source review covered input bounds, privacy, lifecycle, external calls and CI permissions.

Gitleaks 8.30.1 found zero matches in the initial local Git history. CI repeats this check. Trivy 0.77.0 identified 53 high-severity package findings in the initial Debian runtime candidate. The Alpine candidate reduced this to three package occurrences of a single BusyBox advisory. The Dockerfile pins all three packages to the distribution's fixed version, and CI scans the final Linux image. The image scan covers OS package advisories known to the scanner. The application dependencies are checked separately against Hex. [OWASP threat modeling](https://cheatsheetseries.owasp.org/cheatsheets/Threat_Modeling_Cheat_Sheet.html) · [Trivy](https://github.com/aquasecurity/trivy)

The Linux integration job built the non-root image, ran the escript under its read-only settings and verified three actual RabbitMQ 4.4.1 voters. Removing one hypothetical node retained two votes; removing two retained one. Trivy reported zero HIGH/CRITICAL OS-package findings in the patched Linux/amd64 image with its database on the test date. [Broker, container and scan evidence](https://github.com/faveroo/quorumfold/actions/runs/48445294587/job/148807208382)

Only RabbitMQ quorum queues are included. Snapshots are unsigned and collection is sequential. A collector can omit queues or supply untrue voting evidence. The next pilot should check the tool against real change records.
