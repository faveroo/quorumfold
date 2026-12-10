#!/usr/bin/env bash
# Run only on a disposable Linux Docker worker. Use a unique, isolated three-node cluster.
set -euo pipefail
image=rabbitmq:4.4.1-management@sha256:73dca939cbad888a3111f3db20800f1d30d6c66cae55339423bbfa4e7a425fb7
prefix="qf-test-$$"
network="$prefix-net"
scratch=$(mktemp -d)
nodes=()
cleanup() {
  for name in "${nodes[@]}"; do docker rm -fv "$name" >/dev/null 2>&1 || true; done
  docker network rm "$network" >/dev/null 2>&1 || true
  rm -f "$scratch/rabbitmq-queues" "$scratch/snapshot.json" "$scratch/retained.json" "$scratch/lost.json"
  rmdir "$scratch" || true
}
trap cleanup EXIT
docker network create "$network" >/dev/null
export RABBITMQ_ERLANG_COOKIE RABBITMQ_DEFAULT_PASS
RABBITMQ_ERLANG_COOKIE=$(openssl rand -hex 24)
RABBITMQ_DEFAULT_PASS=$(openssl rand -hex 24)
if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
  echo "::add-mask::$RABBITMQ_ERLANG_COOKIE"
  echo "::add-mask::$RABBITMQ_DEFAULT_PASS"
fi
for host in qfa qfb qfc; do
  name="$prefix-$host"
  ports=()
  if [[ "$host" == qfa ]]; then ports=(-p 127.0.0.1::15672); fi
  docker run -d --name "$name" --hostname "$host" --network "$network" --network-alias "$host" \
    "${ports[@]}" -e RABBITMQ_ERLANG_COOKIE -e RABBITMQ_DEFAULT_PASS -e RABBITMQ_DEFAULT_USER=qftest \
    -e 'RABBITMQ_SERVER_ADDITIONAL_ERL_ARGS=+S 2:2' "$image" sh -ec '
      umask 077
      printf "%s" "$RABBITMQ_ERLANG_COOKIE" > /var/lib/rabbitmq/.erlang.cookie
      chown rabbitmq:rabbitmq /var/lib/rabbitmq/.erlang.cookie
      chmod 400 /var/lib/rabbitmq/.erlang.cookie
      exec docker-entrypoint.sh rabbitmq-server
    ' >/dev/null
  nodes+=("$name")
done
for name in "${nodes[@]}"; do
  # A newly created container can answer EPMD before the broker registers itself.
  ready=false
  for attempt in {1..45}; do
    if [[ "$(docker inspect -f '{{.State.Running}}' "$name")" != true ]]; then break; fi
    if docker exec --user rabbitmq "$name" rabbitmq-diagnostics -q check_running >/dev/null 2>&1; then
      ready=true
      break
    fi
    sleep 2
  done
  if [[ "$ready" != true ]]; then
    echo "Broker failed its readiness check on $name" >&2
    docker logs --tail 70 "$name" >&2
    exit 1
  fi
done
for name in "${nodes[@]:1}"; do
  docker exec --user rabbitmq "$name" rabbitmqctl --timeout 60 join_cluster rabbit@qfa
done
export MGMT_PORT=$(docker port "${nodes[0]}" 15672/tcp | cut -d: -f2)
python3 - <<'PY'
import base64, json, os, urllib.request
url = 'http://127.0.0.1:' + os.environ['MGMT_PORT'] + '/api/queues/%2F/orders'
auth = base64.b64encode(('qftest:' + os.environ['RABBITMQ_DEFAULT_PASS']).encode()).decode()
body = json.dumps({'durable': True, 'arguments': {'x-queue-type': 'quorum', 'x-quorum-initial-group-size': 3}}).encode()
with urllib.request.urlopen(urllib.request.Request(url, data=body, method='PUT',
    headers={'Authorization':'Basic '+auth,'Content-Type':'application/json'}), timeout=20) as result:
    assert result.status in (201,204)
PY
export QF_CONTAINER="${nodes[0]}"
cat > "$scratch/rabbitmq-queues" <<'SH'
#!/bin/sh
exec docker exec --user rabbitmq "$QF_CONTAINER" rabbitmq-queues "$@"
SH
chmod 700 "$scratch/rabbitmq-queues"
export PATH="$scratch:$PATH"
for attempt in {1..12}; do
  python3 examples/capture.py / orders > "$scratch/snapshot.json"
  if escript quorumfold check "$scratch/snapshot.json" rabbit@qfa > "$scratch/retained.json"; then break; fi
  sleep 1
done
status=0
escript quorumfold check "$scratch/snapshot.json" rabbit@qfa rabbit@qfb > "$scratch/lost.json" || status=$?
test "$status" = 1
python3 - "$scratch" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
for name, expected in [('retained', 2), ('lost', 1)]:
    row = json.loads((root/(name+'.json')).read_text())['queues'][0]
    assert (row['voters'],row['required'],row['remaining']) == (3,2,expected), row
print('Live RabbitMQ capture: one withdrawal retained majority, two lost majority.')
PY

# Removing an already-observed member must never increase the apparent safety margin.
docker stop -t 15 "${nodes[2]}" >/dev/null
python3 examples/capture.py / orders > "$scratch/snapshot.json"
status=0
escript quorumfold check "$scratch/snapshot.json" rabbit@qfa > "$scratch/lost.json" || status=$?
test "$status" = 1 || test "$status" = 2
python3 - "$scratch/lost.json" <<'PY'
import json, sys
with open(sys.argv[1]) as report:
    assert json.load(report)["queues"][0]["status"] in {"majority_lost", "indeterminate"}
PY
docker start "${nodes[2]}" >/dev/null
for attempt in {1..30}; do
  if python3 examples/capture.py / orders > "$scratch/snapshot.json" &&
     escript quorumfold check "$scratch/snapshot.json" rabbit@qfa > "$scratch/retained.json"; then
    echo "Fresh capture observed recovery of the third voting member."
    exit 0
  fi
  sleep 1
done
echo "Voting membership did not recover within the test window." >&2
exit 1
