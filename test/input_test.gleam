import gleam/bit_array
import gleam/list
import gleam/string
import quorumfold
import quorumfold/input
import quorumfold/model.{Finding, Indeterminate}
import quorumfold/report

fn parse(text) {
  input.parse(bit_array.from_string(text))
}

pub fn reject_ambiguous_and_unbounded_json_test() {
  list.each(
    [
      "",
      "not json",
      "{}{}",
      "{\"x\":1,\"x\":2}",
      "{\"a\":{\"b\":1,\"b\":2}}",
      string.repeat("[", 17) <> "1" <> string.repeat("]", 17),
      "{\"version\":123456789012345678901}",
      "[1" <> string.repeat(",1", 4096) <> "]",
    ],
    fn(bad) {
      let assert Error("invalid_or_excessive_json") = parse(bad)
    },
  )
  let assert Error(_) = input.parse(<<255>>)
  let assert Error("snapshot_too_large") = parse(string.repeat(" ", 1_048_577))
}

pub fn shape_and_types_test() {
  let assert Error("invalid_snapshot_shape") = parse("{}")
  let assert Error("invalid_snapshot_shape") =
    parse("{\"version\":true,\"captured_at\":0,\"queues\":[]}")
  let assert Ok(s) = parse("{\"version\":1,\"captured_at\":3,\"queues\":[]}\n")
  assert s.captured_at == 3
}

pub fn unknown_term_and_role_are_inconclusive_test() {
  let assert Ok(s) =
    parse(
      "{\"version\":1,\"captured_at\":0,\"queues\":[{\"vhost\":\"/\",\"name\":\"q\",\"members\":[{\"Node Name\":\"a\",\"Raft State\":\"noproc\",\"Membership\":\"\",\"Term\":\"\"}]}]}",
    )
  let assert Ok([Finding(_, _, Indeterminate(_))]) = model.review(s, 0, ["a"])
}

pub fn cli_modes_test() {
  let path = "examples/snapshot.json"
  let assert #(0, _) = quorumfold.run(["--help"], 0)
  let assert #(0, _) = quorumfold.run(["--version"], 0)
  let assert #(2, _) = quorumfold.run([], 0)
  let assert #(2, _) = quorumfold.run(["at", "x", path, "rabbit@b"], 0)
  let assert #(2, _) = quorumfold.run(["check", "unknown-snapshot", "a"], 0)
  let assert #(0, _) =
    quorumfold.run(["check", path, "rabbit@b"], 1_700_000_000)
  let assert #(1, _) =
    quorumfold.run(["at", "1700000000", path, "rabbit@a", "rabbit@b"], 0)
  let assert #(2, _) =
    quorumfold.run(["check", path, "rabbit@b"], 1_700_000_301)
  let text =
    report.render(0, 0, ["a"], [Finding("/", "q", Indeterminate("unverified"))])
  assert string.contains(text, "unverified")
}
