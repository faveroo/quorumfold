import gleam/list
import quorumfold/model.{
  Counted, Finding, Indeterminate, Member, Queue, Snapshot,
}

fn member(name, state) {
  Member(name, "voter", state, 4)
}

fn queue() {
  Queue("/", "orders", [
    member("a", "leader"),
    member("b", "follower"),
    member("c", "follower"),
  ])
}

fn review(q, nodes) {
  model.review(Snapshot(1, 100, [q]), 100, nodes)
}

pub fn simultaneous_withdrawal_test() {
  let assert Ok([Finding(_, _, Counted(3, 2, 2))]) = review(queue(), ["a"])
  let assert Ok([Finding(_, _, Counted(3, 2, 1))]) = review(queue(), ["a", "b"])
}

pub fn non_voters_test() {
  let q = queue()
  let q =
    Queue(..q, members: [
      Member("d", "promotable", "follower", 4),
      Member("e", "non_voter", "follower", 4),
      ..q.members
    ])
  let assert Ok([Finding(_, _, Counted(3, 2, 3))]) = review(q, ["d", "e"])
}

pub fn incomplete_evidence_test() {
  let q = queue()
  list.each(
    [
      Member("d", "", "noproc", -1),
      member("d", "candidate"),
      member("d", "leader"),
      Member("d", "voter", "follower", 5),
      Member("d", "voter", "follower", -1),
      Member("d", "promotable", "leader", 4),
    ],
    fn(m) {
      let assert Ok([Finding(_, _, Indeterminate(_))]) =
        review(Queue(..q, members: [m, ..q.members]), ["a"])
    },
  )
  let assert Ok([Finding(_, _, Indeterminate(_))]) =
    review(Queue(..q, members: [member("a", "down")]), ["a"])
}

pub fn offline_voters_stay_in_denominator_test() {
  let q =
    Queue("/", "one", [
      member("a", "leader"),
      member("b", "noproc"),
      member("c", "follower"),
    ])
  let assert Ok([Finding(_, _, Counted(3, 2, 1))]) = review(q, ["a"])
}

pub fn freshness_boundaries_test() {
  let s = Snapshot(1, 100, [queue()])
  let assert Ok(_) = model.review(s, 400, ["a"])
  let assert Error("stale_snapshot") = model.review(s, 401, ["a"])
  let assert Error("invalid_capture_time") = model.review(s, 99, ["a"])
  let assert Error("invalid_capture_time") =
    model.review(Snapshot(..s, captured_at: -1), 0, ["a"])
  let assert Error("unsupported_version") =
    model.review(Snapshot(..s, version: 2), 100, ["a"])
}

pub fn inventory_validation_test() {
  let q = queue()
  let assert Error(_) = model.review(Snapshot(1, 0, []), 0, ["a"])
  let assert Error(_) = model.review(Snapshot(1, 0, [q, q]), 0, ["a"])
  let assert Ok(_) =
    model.review(Snapshot(1, 0, [q, Queue(..q, vhost: "other")]), 0, ["a"])
  list.each(
    [
      Queue(..q, members: []),
      Queue(..q, members: [member("a", "leader"), member("a", "follower")]),
      Queue(..q, vhost: ""),
      Queue(..q, name: "bad\nname"),
    ],
    fn(invalid) {
      let assert Error("invalid_queue_members") = review(invalid, ["a"])
    },
  )
  list.each([[], ["a", "a"], ["unknown"], [""]], fn(nodes) {
    let assert Error(_) = review(q, nodes)
  })
}

pub fn exit_priority_test() {
  let good = Finding("/", "x", Counted(3, 2, 2))
  let lost = Finding("/", "y", Counted(3, 2, 1))
  let unsure = Finding("/", "z", Indeterminate("unknown"))
  assert model.exit_code([good]) == 0
  assert model.exit_code([lost, good]) == 1
  assert model.exit_code([lost, unsure]) == 2
  assert model.exit_code([unsure, lost]) == 2
}
