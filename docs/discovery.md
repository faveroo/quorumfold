# Opportunity review

Research date: 2026-12-09 (São Paulo). This review preceded implementation. The decision concerns two small open-source releases for self-hosted environments.

## Method and selection

We looked for operator accounts, documented failure modes and incumbent tools. User reports establish that somebody experienced a problem. Product documentation establishes mechanisms and existing alternatives. Neither establishes market size, willingness to install another tool or causality. We have no interviews, usage analytics or customer pilots. No project was classified as abandoned on the basis of its commit frequency. Hosted commercial observability is an alternative for teams that can send data off node. Public documentation did not establish comparable pricing.

The eight scores reflect engineering judgment on a 0–10 scale. Scores of 5 indicate a mixed case, 8 indicate direct evidence or a clear fit, and 10 indicate a central operational risk or runtime dependency. Weighted totals use the sum of each score times its weight, divided by 100. A one-point change in BEAM fit or severity moves a total by 0.20.

| Opportunity | Severity 20 | Demand 15 | Gap 15 | BEAM fit 20 | Feasibility 10 | OSS adoption 10 | Differentiation 5 | Upkeep 5 | Total / 10 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Named BEAM mailbox pressure episodes | 9 | 8 | 8 | 10 | 9 | 8 | 8 | 9 | 8.75 |
| RabbitMQ multi-node withdrawal review | 10 | 9 | 8 | 8 | 9 | 8 | 8 | 9 | 8.70 |
| Collector spool exhaustion forecast | 9 | 8 | 6 | 7 | 8 | 8 | 5 | 7 | 7.50 |
| NATS consumer redelivery budget review | 8 | 7 | 7 | 8 | 7 | 7 | 6 | 7 | 7.35 |
| Restore-drill evidence freshness | 10 | 7 | 7 | 5 | 8 | 8 | 6 | 7 | 7.35 |
| Postgres replication-slot storage budgeting | 9 | 9 | 6 | 5 | 8 | 8 | 5 | 8 | 7.30 |
| MQTT durable session backlog budgeting | 8 | 7 | 6 | 9 | 6 | 7 | 5 | 6 | 7.20 |
| Kafka offset reset review | 9 | 7 | 5 | 7 | 7 | 7 | 5 | 6 | 6.95 |
| Prometheus alert transition fixtures | 7 | 8 | 4 | 5 | 9 | 8 | 4 | 8 | 6.50 |
| SQLite checkpoint starvation diagnosis | 8 | 7 | 6 | 4 | 8 | 7 | 5 | 7 | 6.45 |

| Opportunity | Source IDs | Rationale and trade-off |
| --- | --- | --- |
| Named BEAM mailbox pressure episodes | 4, 5, 6 | Operators already inspect mailbox lengths. Recon and OTP tracing are strong alternatives. A bounded pull interface with sampled persistence, recovery and PID replacement fits the runtime directly. |
| RabbitMQ multi-node withdrawal review | 1, 2, 3 | Unavailability affects all clients of a queue. The operator and CLI already check one node. An offline review of several nodes has a smaller scope and can run wherever RabbitMQ operators already have OTP. |
| Collector spool exhaustion forecast | 7 | Exporter stalls can drop telemetry. Collector queue metrics and persistent storage already cover much of the problem. Forecasts depend on the exporter and retention model. |
| NATS consumer redelivery budget review | 9 | Ack deadlines and retry schedules interact. JetStream has explicit limits. Estimating consumer work would need workload measurements. |
| Restore-drill evidence freshness | 10 | An incomplete restore has serious consequences. Velero documents item-level outcomes. Evidence exchange across tools needs adapters and trust agreements. |
| Postgres replication-slot storage budgeting | 8 | WAL retention can fill disks. PostgreSQL exposes limits and slot views. A separate BEAM process brings little to a SQL alert. |
| MQTT durable session backlog budgeting | 14 | Intermittently connected clients accumulate messages. EMQX has durable sessions and limits. Accurate forecasting needs broker-specific retention and traffic data. |
| Kafka offset reset review | 13 | An incorrect reset can replay or skip work. Kafka already previews changes and exports plans. Independent validation adds another versioned client. |
| Prometheus alert transition fixtures | 12 | Missed alarms matter. Promtool already exercises rule timelines. The remaining opportunity is generating representative fixtures, which needs real traces. |
| SQLite checkpoint starvation diagnosis | 11 | Long readers can prevent checkpoints. An application close to SQLite has better lock visibility. A BEAM agent would often expand the installation footprint. |

## Evidence register

All links were consulted on the research date. Versioned pages and dated threads are distinguished from living manuals.

1. A RabbitMQ user reported queues going down during rolling restarts under queue churn. This is a workload report, not validation of an offline planner. [Discussion #11105](https://github.com/rabbitmq/rabbitmq-server/discussions/11105)
2. RabbitMQ documents live single-node criticality checks and the Cluster Operator's reconciliation and reachability limits. The need to compare simultaneous withdrawals outside Kubernetes is our inference. [Upgrade guide](https://www.rabbitmq.com/docs/upgrade) · [Operator quorum status](https://www.rabbitmq.com/kubernetes/operator/quorum-status)
3. Amazon MQ describes the operational distinction between a synchronizing replica and a voting member. RabbitMQ exposes membership in its status rows. [AWS engineering account, 2024](https://aws.amazon.com/blogs/compute/introducing-quorum-queues-on-amazon-mq-for-rabbitmq/) · [RabbitMQ 4.3 status implementation](https://github.com/rabbitmq/rabbitmq-server/blob/v4.3.0/deps/rabbit/src/rabbit_quorum_queue.erl)
4. A 2019 Elixir Forum thread describes a pipeline with up to 65 workers and asks about queue-length sampling on the request path. Another thread reports finding production bugs from mailbox length. Neither quantifies the frequency of this pattern. [Polling cost](https://elixirforum.com/t/is-erlang-process-info-pid-message-queue-len-a-heavy-operation/20358) · [GenServer queue length, 2018](https://elixirforum.com/t/message-queue-length-of-a-genserver/15513)
5. OTP already has threshold crossings and hysteresis for long queues. Observer displays queue lengths. The remaining hypothesis is demand for application-selected labels, consecutive observations, explicit evidence gaps and pull delivery. [OTP trace sessions](https://www.erlang.org/doc/apps/kernel/trace.html) · [Observer](https://www.erlang.org/doc/apps/observer/observer_ug.html)
6. Recon supports ad hoc top-process and windowed investigation, and telemetry_poller provides scheduling. An application can assemble this functionality itself. [Recon](https://ferd.github.io/recon/recon.html) · [telemetry_poller](https://hexdocs.pm/telemetry_poller/)
7. Collector resiliency documents retry, buffering, persistent queues and loss conditions. [OpenTelemetry](https://opentelemetry.io/docs/collector/resiliency/)
8. PostgreSQL documents slot retention limits and the risk of retaining WAL. [PostgreSQL 19](https://www.postgresql.org/docs/19/runtime-config-replication.html)
9. The consumer specification details redelivery, backoff and maximum pending acknowledgements. [NATS JetStream](https://docs.nats.io/nats-concepts/jetstream/consumers)
10. The restore reference documents phases, item handling and operator responsibilities. The cross-tool demand remains a hypothesis. [Velero](https://velero.io/docs/main/restore-reference/)
11. The SQLite manual explains how active readers interfere with checkpoint progress. [SQLite WAL](https://www.sqlite.org/wal.html)
12. Prometheus ships rule unit tests with input series and expected alerts. [Promtool](https://prometheus.io/docs/prometheus/latest/configuration/unit_testing_rules/)
13. Kafka documents reset-offset execution, dry runs and export. [Kafka operations](https://kafka.apache.org/41/operations/basic-kafka-operations/)
14. EMQX documents how session and message persistence works across disconnects. [Durable sessions](https://docs.emqx.com/en/emqx/latest/durability/durability_introduction.html)

## Decision and validation debt

QuorumFold serves maintenance reviewers with a portable, credential-free calculation over RabbitMQ evidence. MboxStreak serves BEAM application maintainers inside a running VM. They use different inputs, have different release artifacts and fail independently. Both address problems that predate Gleam. GitHub repository-name search and Hex package lookup returned no matching names on the research date. This was a collision check, not trademark clearance.

The first pilot for QuorumFold should compare archived change proposals against live per-node checks and incident notes. The first MboxStreak pilot should compare onset and recovery events with an operator's own annotations. Both pilots require consenting operators and remain open.
