"""Black-box tests for the exported escript and its process exit codes."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

EXAMPLE = Path("examples/snapshot.json")


def run(*args):
    p = subprocess.run(["escript", "quorumfold", *map(str, args)], capture_output=True, timeout=15)
    return p.returncode, json.loads(p.stdout)


class CommandTests(unittest.TestCase):
    def test_joint_withdrawal(self):
        code, data = run("at", 1700000000, EXAMPLE, "rabbit@b", "rabbit@c")
        self.assertEqual(code, 1)
        self.assertEqual([q["status"] for q in data["queues"]], ["majority_lost", "majority_retained"])

    def test_inclusive_age_boundary(self):
        self.assertEqual(run("at", 1700000300, EXAMPLE, "rabbit@d")[0], 0)
        self.assertEqual(run("at", 1700000301, EXAMPLE, "rabbit@d")[1]["error"], "stale_snapshot")

    def test_rejects_missing_plan_target(self):
        self.assertEqual(run("at", 1700000000, EXAMPLE, "rabbit@missing")[0], 2)

    def test_file_boundaries_and_interrupted_capture(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work, "capture.json")
            for blob in [b"", b'{"version":1,', b" " * 1048577]:
                path.write_bytes(blob)
                self.assertEqual(run("check", path, "node")[0], 2)
            self.assertEqual(run("check", work, "node")[0], 2)

    def test_unknown_member_blocks_scope(self):
        with tempfile.TemporaryDirectory() as work:
            data = json.loads(EXAMPLE.read_bytes())
            data["queues"][1]["members"][0]["Membership"] = ""
            path = Path(work, "uncertain.json")
            path.write_text(json.dumps(data))
            code, report = run("at", 1700000000, path, "rabbit@a", "rabbit@b")
            self.assertEqual(code, 2)
            self.assertEqual(report["queues"][1]["status"], "indeterminate")

if __name__ == "__main__":
    unittest.main(verbosity=2)
