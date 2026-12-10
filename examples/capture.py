"""Capture one or more explicitly named quorum queues via a trusted local RabbitMQ CLI (POSIX)."""
import json
import os
import subprocess
import sys
import time

MAX_BYTES = 1_048_576


def checked_object(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError("duplicate JSON key")
    return obj


def capture(names):
    if not names or len(names) % 2 or len(names) > 8192:
        raise ValueError("expected VHOST QUEUE pairs")
    pairs = list(zip(names[::2], names[1::2]))
    if len(set(pairs)) != len(pairs):
        raise ValueError("duplicate queue")
    for name in names:
        if not name or len(name.encode()) > 255 or name.startswith("-") or not name.isprintable():
            raise ValueError("unsupported queue or vhost identifier")
    since = int(time.time())
    deadline = time.monotonic() + 300
    queues = []
    size = 0
    for vhost, name in pairs:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise ValueError("capture window exceeded")
        completed = subprocess.run(
            ["rabbitmq-queues", "--quiet", "--formatter", "json", "--vhost", vhost, "quorum_status", name],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=min(30, remaining), check=True,
        )
        if len(completed.stdout) > MAX_BYTES:
            raise ValueError("excessive status output")
        members = json.loads(completed.stdout, object_pairs_hook=checked_object)
        if not isinstance(members, list) or not 1 <= len(members) <= 64:
            raise ValueError("expected status rows for a single queue")
        row = {"vhost": vhost, "name": name, "members": members}
        size += len(json.dumps(row, separators=(",", ":")).encode())
        if size > MAX_BYTES:
            raise ValueError("snapshot exceeds the input limit")
        queues.append(row)
    document = json.dumps({"version": 1, "captured_at": since, "queues": queues}, separators=(",", ":"))
    if len(document.encode()) + 1 > MAX_BYTES or time.monotonic() > deadline:
        raise ValueError("snapshot exceeds capture limits")
    return document


if __name__ == "__main__":
    if os.name != "posix":
        raise SystemExit("Run the optional capture helper on the POSIX broker administration host.")
    try:
        print(capture(sys.argv[1:]))
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        print(f"Capture failed ({type(error).__name__}). Inspect the named queues with the local RabbitMQ CLI.", file=sys.stderr)
        raise SystemExit(2)
