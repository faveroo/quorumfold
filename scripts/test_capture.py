"""Exercise the POSIX capture boundary with controlled subprocesses."""
from pathlib import Path
import os
import subprocess
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "examples"))
import capture


@unittest.skipUnless(os.name == "posix", "POSIX collection helper")
class CaptureTests(unittest.TestCase):
    def invoke(self, code, timeout=3, limit=32):
        return capture.command_output([sys.executable, "-c", code], timeout, limit)

    def test_byte_limit(self):
        self.assertEqual(self.invoke("print('x'*31)"), b"x"*31 + b"\n")
        with self.assertRaises(ValueError):
            self.invoke("print('x'*1000)")

    def test_process_deadline_and_failure(self):
        with self.assertRaises(subprocess.TimeoutExpired):
            self.invoke("import time;time.sleep(10)", timeout=.15)
        with self.assertRaises(subprocess.CalledProcessError):
            self.invoke("raise SystemExit(3)")

    def test_invalid_inventory_never_invokes_cli(self):
        with patch.object(capture, "command_output", side_effect=AssertionError):
            for names in [[], ["/"], ["/","-q"], ["/","x","/","x"], ["/","bad\nline"]]:
                with self.assertRaises(ValueError):
                    capture.capture(names)

    def test_invalid_or_ambiguous_status(self):
        for raw in [b"[]", b'{"result":"ok"}', b'[{"Membership":"voter","Membership":""}]']:
            with patch.object(capture, "command_output", return_value=raw):
                with self.assertRaises(ValueError):
                    capture.capture(["/","orders"])

if __name__ == "__main__":
    unittest.main(verbosity=2)
