# Maintainer notes

Read README.md and docs/design.md before changing public behavior. Keep policy decisions in Gleam. Review new Erlang FFI calls against the trust boundaries. Preserve error semantics, resource limits and the existing tests.

Use the verification commands in CONTRIBUTING.md. Update the contract, examples and changelog for visible changes. Never commit captured production data, package credentials, VM cookies or local build output.
