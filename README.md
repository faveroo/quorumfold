# QuorumFold

Review the voting impact of taking several RabbitMQ nodes out of service at the same time. QuorumFold reads a saved inventory of quorum queues, checks the voting roles and reports the remaining votes for each queue. A change reviewer can attach the JSON result to a maintenance proposal and replay it later.

A three-member queue can tolerate either of two nodes going away separately. Taking both out together leaves one vote. RabbitMQ's live pre-stop checks remain part of the actual maintenance procedure. QuorumFold answers the earlier, scoped question for a proposed set of withdrawals. [RabbitMQ upgrade guide](https://www.rabbitmq.com/docs/upgrade)

## Run the example

Install Erlang/OTP 29, then download the escript, LICENSE, NOTICE and SHA256SUMS from the [release](https://github.com/faveroo/quorumfold/releases/tag/v0.1.0). In the directory containing the four files:

```sh
sha256sum -c SHA256SUMS
escript quorumfold --version
```

To build from source and replay the included two-queue example, use Gleam 1.19.2 and OTP 29.1.2:

```sh
git clone --branch v0.1.0 https://github.com/faveroo/quorumfold.git
cd quorumfold
gleam export escript
escript quorumfold at 1700000000 examples/snapshot.json rabbit@b rabbit@c
```

The command exits with 1. The `orders` queue retains one of three votes and requires two. The `receipts` queue retains two. Run the same command with just `rabbit@b` to see exit 0. Windows uses the same `escript` commands.

## Capture a scope and evaluate it

On a trusted POSIX administration host with Python 3 and a configured RabbitMQ CLI, pass each vhost and queue as a pair. The capture calls the local `rabbitmq-queues quorum_status` command for each pair. Use a protected directory and a temporary file so a failed collection cannot replace your previous inventory.

```sh
umask 077
python3 examples/capture.py / orders / receipts > snapshot.tmp && mv snapshot.tmp snapshot.json
escript quorumfold check snapshot.json rabbit@a rabbit@b
```

This command needs an administrator-supplied complete list for the intended scope. The helper records the capture's start time and collects sequentially. A queue or vhost beginning with a dash requires manual assembly. Only the capture utility needs existing broker access. The review executable requires a local file and a clock.

The version-1 envelope contains integer `version: 1`, Unix `captured_at` in seconds and a nonempty `queues` array. Each queue has `vhost`, `name` and `members`. Supply the unmodified JSON rows from `rabbitmq-queues --quiet --formatter json --vhost VHOST quorum_status QUEUE` as members. The parser reads `Node Name`, `Membership`, `Raft State` and `Term`. The example gives a complete envelope. Unknown membership, ambiguous leadership or inconsistent live voting terms makes the affected finding inconclusive. The maximum age is 300 seconds, inclusive. Use `at` only for historical replay.

| Exit | Meaning |
| ---: | --- |
| 0 | Every supplied queue retains a voting majority under the proposed withdrawals. |
| 1 | At least one supplied queue loses or lacks a majority; all findings were determinate. |
| 2 | Invalid arguments/evidence, an unknown plan node, or at least one inconclusive queue. |

Successful parsing produces a JSON object with timestamps, withdrawal set and ordered per-queue findings. Counts include configured voters only. Inconclusive rows carry a reason. Structural failures produce a fixed JSON error without echoing input.

## Self-hosting and limits

Run the escript as an unprivileged local user on Windows or Linux. The executable has no runtime configuration variables, credentials, network dependency, daemon or persistent database. Gleam provides the typed voting model. Its Erlang target shares the portable runtime used by RabbitMQ and the OTP JSON parser provides bounded decoder hooks.

The optional container builds from pinned images and runs as UID 65532:

```sh
docker build -t quorumfold:0.1.0 .
docker run --rm --read-only --network none --cap-drop ALL \
  -v "$PWD/examples:/input:ro" quorumfold:0.1.0 at 1700000000 /input/snapshot.json rabbit@b
```

Keep snapshot and report files in your own protected archive if you need replay. Upgrade by verifying a new artifact and replaying a known snapshot. A failed command leaves its input file untouched. Input is limited to one regular file of 1 MiB, 4,096 queues, 64 members per queue and 64 distinct withdrawals. Choose a file in a directory controlled by the reviewer.

This calculation covers explicitly inventoried quorum queues. Network reachability, committed configuration changes, replica catch-up, Khepri, streams, other vhosts and changes after capture require independent checks. The program cannot verify the collector's honesty or that the inventory covers the entire cluster.

## Development

See [design and threat model](docs/design.md), [validation and benchmarks](docs/validation.md), [opportunity research](docs/discovery.md), [roadmap](ROADMAP.md) and [contributing](CONTRIBUTING.md). The Apache-2.0 license permits internal use and redistribution and includes a patent grant. The locked Gleam runtime and test dependencies use the same license.
