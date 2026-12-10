//// Vote arithmetic for a closed, operator-supplied inventory.

import gleam/list
import gleam/result
import gleam/set.{type Set}
import gleam/string

pub type Member {
  Member(node: String, role: String, state: String, term: Int)
}

pub type Queue {
  Queue(vhost: String, name: String, members: List(Member))
}

pub type Snapshot {
  Snapshot(version: Int, captured_at: Int, queues: List(Queue))
}

pub type Decision {
  Counted(voters: Int, required: Int, remaining: Int)
  Indeterminate(reason: String)
}

pub type Finding {
  Finding(vhost: String, queue: String, decision: Decision)
}

const max_age_seconds = 300

const max_queues = 4096

const max_members = 64

const max_withdrawals = 64

fn identifier(value: String) -> Bool {
  string.code_unit_size(value) > 0
  && string.code_unit_size(value) <= 255
  && list.all(string.to_utf_codepoints(value), fn(cp) {
    let n = string.utf_codepoint_to_int(cp)
    n >= 32 && { n < 127 || n > 159 }
  })
}

fn unique(values: List(a)) -> Bool {
  set.size(set.from_list(values)) == list.length(values)
}

fn valid_queue(queue: Queue) -> Bool {
  let nodes = list.map(queue.members, fn(m) { m.node })
  identifier(queue.vhost)
  && identifier(queue.name)
  && nodes != []
  && list.length(nodes) <= max_members
  && list.all(nodes, identifier)
  && unique(nodes)
}

fn online(member: Member) -> Bool {
  member.state == "leader" || member.state == "follower"
}

fn understood(member: Member) -> Bool {
  case member.role {
    "promotable" | "non_voter" ->
      case member.state {
        "follower" | "down" | "noproc" | "nodedown" | "unavailable" -> True
        _ -> False
      }
    "voter" ->
      case member.state {
        "leader" | "follower" -> member.term >= 0
        "down" | "noproc" | "nodedown" | "unavailable" -> True
        _ -> False
      }
    _ -> False
  }
}

fn decide(queue: Queue, withdrawn: Set(String)) -> Decision {
  let voters = list.filter(queue.members, fn(m) { m.role == "voter" })
  let active = list.filter(voters, online)
  let leaders = list.filter(active, fn(m) { m.state == "leader" })
  case list.all(queue.members, understood), leaders {
    False, _ -> Indeterminate("unconfirmed_membership_or_state")
    True, [leader] -> {
      case list.all(active, fn(m) { m.term == leader.term }) {
        False -> Indeterminate("conflicting_terms")
        True -> {
          let total = list.length(voters)
          let remaining =
            list.count(active, fn(m) { !set.contains(withdrawn, m.node) })
          Counted(total, total / 2 + 1, remaining)
        }
      }
    }
    True, _ -> Indeterminate("expected_one_voting_leader")
  }
}

/// Validate the entire scope before emitting any per-queue conclusion.
pub fn review(
  snapshot: Snapshot,
  now: Int,
  nodes: List(String),
) -> Result(List(Finding), String) {
  let Snapshot(version:, captured_at:, queues:) = snapshot
  case Nil {
    _ if version != 1 -> Error("unsupported_version")
    _ if captured_at < 0 || now < captured_at -> Error("invalid_capture_time")
    _ if now - captured_at > max_age_seconds -> Error("stale_snapshot")
    _ -> review_inventory(queues, nodes)
  }
}

fn review_inventory(
  queues: List(Queue),
  nodes: List(String),
) -> Result(List(Finding), String) {
  let queue_keys = list.map(queues, fn(q) { #(q.vhost, q.name) })
  case queues == [] || list.length(queues) > max_queues || !unique(queue_keys) {
    True -> Error("invalid_queue_inventory")
    False -> {
      use _ <- result.try(case list.all(queues, valid_queue) {
        True -> Ok(Nil)
        False -> Error("invalid_queue_members")
      })
      let inventory =
        list.fold(queues, set.new(), fn(acc, q) {
          list.fold(q.members, acc, fn(seen, m) { set.insert(seen, m.node) })
        })
      let plan = set.from_list(nodes)
      case
        nodes != []
        && list.length(nodes) <= max_withdrawals
        && list.all(nodes, identifier)
        && unique(nodes)
        && set.is_subset(plan, inventory)
      {
        False -> Error("invalid_or_unknown_withdrawal")
        True ->
          Ok(
            list.map(queues, fn(q) { Finding(q.vhost, q.name, decide(q, plan)) }),
          )
      }
    }
  }
}

pub fn exit_code(findings: List(Finding)) -> Int {
  list.fold(findings, 0, fn(code, finding) {
    case code, finding.decision {
      _, Indeterminate(_) -> 2
      0, Counted(_, required, remaining) if remaining < required -> 1
      _, _ -> code
    }
  })
}
