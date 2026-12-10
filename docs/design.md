# Maintenance review design

## Operator and contract

A change reviewer has status exports for an explicitly enumerated set of RabbitMQ quorum queues. They want to compare taking a set of nodes out together. The deliverable is a single offline escript with a JSON result. Live membership changes, permissions, network partitions, Khepri, streams, classic queues and orchestration belong to the broker and its operators.

| Requirement | Release acceptance |
| --- | --- |
| Evaluate one simultaneous withdrawal against every supplied queue | For three voting members, withdrawing two loses majority even when each one alone preserves it. |
| Count configured votes correctly | Only confirmed voters enter the denominator. Only leader/follower voters in the observed term can contribute to remaining votes. Unknown membership or contradictory leadership yields an inconclusive result. |
| Maintain evidence quality | Empty, malformed, duplicate, stale, future or out-of-scope input cannot produce a successful exit. Every requested node must appear in the inventory. |
| Integrate with change review | Output valid JSON, use distinct process exit codes, support reproducible evaluation at an explicit Unix time, and include a repeatable capture recipe. |
| Bound cost and preserve privacy | Read one local regular file with a 1 MiB byte ceiling, maximum nesting 16, 4,096 queues, 64 members per queue, 64 proposed withdrawals. Open no sockets and log no raw inputs on failure. |

## Data flow

```mermaid
flowchart LR
  A[RabbitMQ quorum_status exports] --> B[Operator-owned snapshot]
  B --> C[Bounded local reader and strict JSON parser]
  C --> D[Typed validation and per-queue vote calculation]
  E[Withdrawal set and evaluation time] --> D
  D --> F[JSON evidence and exit status]
```

The versioned object comprises a capture time and a list of queue identities with native status rows. Queue identity is the pair of vhost and name. The snapshot represents a trusted assertion of completeness for that scope. A process synchronously handles one bounded batch. There is no mailbox, shared database or partial write to recover. A reviewer can retry the same immutable input and evaluation time.

## ADR 1 · Portable offline calculation

Accepted. A short-lived escript shares the Erlang runtime available to many RabbitMQ operators and directly accepts their CLI's JSON rows. The BEAM provides a portable runtime and its standard JSON decoder. A standalone native binary could reduce startup cost. An in-cluster agent would require credentials, deployment and stronger freshness guarantees. Keep validation and vote arithmetic in Gleam. Limit Erlang to the CLI boundary, filesystem and decoder features inaccessible through standard Gleam APIs.

## ADR 2 · Conservative three-way decisions

Accepted. Treat missing voting roles, unrecognized states, inconsistent terms and incomplete leadership observations as inconclusive. Cap freshness at 300 seconds for this release. Never infer that a planned node is already down because its name is absent. Keep normal broker pre-stop checks during the change. A point-in-time arithmetic result cannot establish reachability, catch-up or queue coverage at shutdown.

## Threat model

| Asset / boundary | Agent and abuse scenario | Impact | Control and residual risk |
| --- | --- | --- | --- |
| Audit artifact from a collector | Mistaken or dishonest collector omits a queue or forges topology/time | Misleading change review | Show scope and observation time, require fresh explicit inventory, document trust in the collector. Authenticity and completeness require a separate operational control. |
| Parser in reviewer process | Malformed artifact, repeated fields, large nested objects or duplicates | Resource pressure or ambiguous interpretation | Bounded reads, depth and cardinality limits, reject duplicate keys and identities. Operators choose the local path. |
| Operator terminal and CI | Untrusted labels or parse errors reveal topology or inject control sequences | Log disclosure | Emit JSON with escaped strings, reject control characters in identities, use fixed input errors. Access to successful reports remains sensitive. |
| Package and automation | Dependency substitution or write-capable PR workflow | Compromised build | Commit checksummed manifest, use immutable action references, read-only CI, audit dependencies. Runtime and build host remain trusted. |

## Performance budgets and recovery

On a development host, target a 1,000-queue, three-voter evaluation in under 2 seconds including VM startup, less than 256 MiB of peak process working set, and CPU time under 2 seconds per command. Target cold startup below 2 seconds and throughput above 500 queues/s with a single invocation. The program stores no persistent state. Parallel CI jobs run separate OS processes. Recovery is a fresh invocation against the same input. Benchmark definitions and observed values belong in the validation report.
