# Contributing

Open an issue with a concrete maintenance scenario and sanitized topology. Work on a topic branch. Keep each Conventional Commit focused on one change and include a regression test when behavior changes.

Install Gleam 1.19.2, Erlang/OTP 29.1.2 and Python 3.11 or later. Run the following from the repository root.

```sh
gleam format --check src test
gleam build --warnings-as-errors
gleam test
escript scripts/coverage.escript
python3 scripts/audit.py
gleam export escript\npython3 scripts/smoke.py
```

The dependency audit checks Hex retirement records, published advisories and the actual SHA-256 of each locked archive. It requires outbound HTTPS during development and CI. Runtime operation is local. Contributions are licensed under Apache-2.0. Use the pull request template and allow the required checks to finish.

For a release, update the package version and changelog, verify the acceptance criteria and merge the reviewed branch. Push the matching semantic-version tag. The tag workflow repeats validation, checks the version and creates the release with checksums. GitHub Releases is the distribution channel for 0.1.0.
