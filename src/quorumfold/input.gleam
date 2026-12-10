//// Decode the versioned envelope and unmodified RabbitMQ quorum_status rows.

import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/result
import quorumfold/model.{
  type Member, type Queue, type Snapshot, Member, Queue, Snapshot,
}

@external(erlang, "quorumfold_io", "read_regular")
fn read_regular(path: String) -> Result(BitArray, String)

@external(erlang, "quorumfold_io", "strict_json")
fn strict_json(bytes: BitArray) -> Result(Dynamic, String)

fn member() -> decode.Decoder(Member) {
  use node <- decode.field("Node Name", decode.string)
  use state <- decode.field("Raft State", decode.string)
  use role <- decode.field("Membership", decode.string)
  let term =
    decode.one_of(decode.int, or: [decode.map(decode.string, fn(_) { -1 })])
  use term <- decode.optional_field("Term", -1, term)
  decode.success(Member(node, role, state, term))
}

fn queue() -> decode.Decoder(Queue) {
  use vhost <- decode.field("vhost", decode.string)
  use name <- decode.field("name", decode.string)
  use members <- decode.field("members", decode.list(member()))
  decode.success(Queue(vhost, name, members))
}

fn snapshot() -> decode.Decoder(Snapshot) {
  use version <- decode.field("version", decode.int)
  use time <- decode.field("captured_at", decode.int)
  use queues <- decode.field("queues", decode.list(queue()))
  decode.success(Snapshot(version, time, queues))
}

pub fn parse(bytes: BitArray) -> Result(Snapshot, String) {
  use value <- result.try(strict_json(bytes))
  decode.run(value, snapshot())
  |> result.map_error(fn(_) { "invalid_snapshot_shape" })
}

pub fn load(path: String) -> Result(Snapshot, String) {
  use bytes <- result.try(read_regular(path))
  parse(bytes)
}
