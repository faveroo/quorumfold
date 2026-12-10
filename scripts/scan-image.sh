#!/usr/bin/env bash
# Scan the locally built Linux image with a checksum-verified Trivy binary.
set -euo pipefail
scratch=$(mktemp -d)
trap 'rm -f "$scratch/trivy.tar.gz" "$scratch/trivy"; rmdir "$scratch"' EXIT
curl --fail --silent --show-error --location --retry 2 \
  https://github.com/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_Linux-64bit.tar.gz \
  -o "$scratch/trivy.tar.gz"
(cd "$scratch" && echo 'c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6  trivy.tar.gz' | sha256sum -c -)
tar -xzf "$scratch/trivy.tar.gz" -C "$scratch" trivy
"$scratch/trivy" image --image-src docker --disable-telemetry --no-progress \
  --scanners vuln --severity HIGH,CRITICAL --exit-code 1 quorumfold:test
