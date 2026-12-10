"""Capture one or more explicitly named quorum queues via a trusted local RabbitMQ CLI (POSIX)."""
import json
import os
import selectors
import signal
import subprocess
import sys
import time

MAX_BYTES = 1_048_576


def checked_object(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError("duplicate JSON key")
    return obj


def command_output(command, timeout, limit=MAX_BYTES):
    """Read a bounded byte stream under one wall-clock deadline, including child exit."""
    deadline = time.monotonic() + timeout
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                          start_new_session=True) as child:
        try:
            with selectors.DefaultSelector() as ready:
                ready.register(child.stdout, selectors.EVENT_READ)
                output = bytearray()
                while True:
                    remaining = deadline - time.monotonic()
                    if remaining <= 0 or not ready.select(remaining):
                        raise subprocess.TimeoutExpired(command, timeout)
                    block = os.read(child.stdout.fileno(), min(65536, limit + 1 - len(output)))
                    if not block:
                        break
                    output.extend(block)
                    if len(output) > limit:
                        raise ValueError("excessive status output")
            status = child.wait(timeout=max(0, deadline - time.monotonic()))
            if status:
                raise subprocess.CalledProcessError(status, command)
            return bytes(output)
        except BaseException:
            try:
                os.killpg(child.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            raise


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
        output = command_output(
            ["rabbitmq-queues", "--quiet", "--formatter", "json", "--vhost", vhost, "quorum_status", name],
            timeout=min(30, remaining),
        )
        members = json.loads(output, object_pairs_hook=checked_object)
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
