import gleam/int
import gleam/list
import quorumfold/model.{Counted, Finding, Member, Queue, Snapshot}

fn subsets(nodes: List(String)) -> List(List(String)) {
  case nodes {
    [] -> [[]]
    [first, ..rest] -> {
      let tail = subsets(rest)
      list.append(tail, list.map(tail, fn(s) { [first, ..s] }))
    }
  }
}

// Check all simultaneous plans against a direct majority inequality in groups of sizes 1–7.
pub fn exhaustive_majority_law_test() {
  list.each([1, 2, 3, 4, 5, 6, 7], fn(size) {
    let names =
      list.map(list.take(["a", "b", "c", "d", "e", "f", "g"], size), fn(s) { s })
    let members =
      list.map(names, fn(n) {
        let state = case n {
          "a" -> "leader"
          _ -> "follower"
        }
        Member(n, "voter", state, 1)
      })
    let snapshot =
      Snapshot(1, 0, [
        Queue("/", int.to_string(size), [
          Member("learner", "promotable", "follower", 1),
          ..members
        ]),
      ])
    list.each(subsets(names), fn(removed) {
      let assert Ok([Finding(_, _, Counted(votes, required, remaining))]) =
        model.review(snapshot, 0, ["learner", ..removed])
      assert votes == size
      assert remaining == size - list.length(removed)
      assert { remaining >= required } == { remaining * 2 > size }
    })
  })
}
