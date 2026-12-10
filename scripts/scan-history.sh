#!/usr/bin/env bash
# GitHub-hosted Linux x64 quality job.
set -euo pipefail
scratch=$(mktemp -d)
trap 'rm -f "$scratch/gitleaks.tar.gz" "$scratch/gitleaks"; rmdir "$scratch"' EXIT
curl --fail --silent --show-error --location --retry 2 \
  https://github.com/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_linux_x64.tar.gz \
  -o "$scratch/gitleaks.tar.gz"
(cd "$scratch" && echo '551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb  gitleaks.tar.gz' | sha256sum -c -)
tar -xzf "$scratch/gitleaks.tar.gz" -C "$scratch" gitleaks
"$scratch/gitleaks" git --redact --no-banner --log-opts=--all .
