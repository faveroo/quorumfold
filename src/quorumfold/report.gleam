import gleam/json.{type Json}
import quorumfold/model.{type Finding, Counted, Indeterminate}

pub fn error(reason: String) -> String {
  json.object([#("version", json.int(1)), #("error", json.string(reason))])
  |> json.to_string
}

fn finding(f: Finding) -> Json {
  let identity = [
    #("vhost", json.string(f.vhost)),
    #("queue", json.string(f.queue)),
  ]
  case f.decision {
    Indeterminate(reason) ->
      json.object([
        #("status", json.string("indeterminate")),
        #("reason", json.string(reason)),
        ..identity
      ])
    Counted(total, required, remaining) -> {
      let status = case remaining >= required {
        True -> "majority_retained"
        False -> "majority_lost"
      }
      json.object([
        #("status", json.string(status)),
        #("voters", json.int(total)),
        #("required", json.int(required)),
        #("remaining", json.int(remaining)),
        ..identity
      ])
    }
  }
}

pub fn render(
  captured: Int,
  evaluated: Int,
  nodes: List(String),
  findings: List(Finding),
) -> String {
  json.object([
    #("version", json.int(1)),
    #("captured_at", json.int(captured)),
    #("evaluated_at", json.int(evaluated)),
    #("withdraw", json.array(nodes, json.string)),
    #("queues", json.array(findings, finding)),
  ])
  |> json.to_string
}
