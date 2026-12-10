//// Offline change-review command. Use `check` for current evidence and `at` to replay a saved observation.

import gleam/int
import gleam/io
import gleam/result
import quorumfold/input
import quorumfold/model
import quorumfold/report

@external(erlang, "quorumfold_io", "args")
fn arguments() -> List(String)

@external(erlang, "quorumfold_io", "now_seconds")
fn now_seconds() -> Int

@external(erlang, "erlang", "halt")
fn halt(code: Int) -> Nil

fn assess(
  path: String,
  nodes: List(String),
  now: Int,
) -> Result(#(Int, String), String) {
  use snapshot <- result.try(input.load(path))
  use findings <- result.try(model.review(snapshot, now, nodes))
  Ok(#(
    model.exit_code(findings),
    report.render(snapshot.captured_at, now, nodes, findings),
  ))
}

pub fn run(args: List(String), now: Int) -> #(Int, String) {
  let outcome = case args {
    ["--help"] ->
      Ok(#(
        0,
        "Usage: quorumfold check SNAPSHOT NODE [NODE ...]\n       quorumfold at UNIX_SECONDS SNAPSHOT NODE [NODE ...]\nExit 0 retained, 1 majority lost, 2 invalid or inconclusive.",
      ))
    ["--version"] -> Ok(#(0, "quorumfold 0.1.0"))
    ["check", path, node, ..rest] -> assess(path, [node, ..rest], now)
    ["at", raw, path, node, ..rest] -> {
      use time <- result.try(
        int.parse(raw) |> result.map_error(fn(_) { "invalid_evaluation_time" }),
      )
      assess(path, [node, ..rest], time)
    }
    _ -> Error("invalid_arguments")
  }
  case outcome {
    Ok(response) -> response
    Error(reason) -> #(2, report.error(reason))
  }
}

pub fn main() -> Nil {
  let #(code, message) = run(arguments(), now_seconds())
  io.println(message)
  halt(code)
}
