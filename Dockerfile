FROM ghcr.io/gleam-lang/gleam:v1.19.2-erlang@sha256:e125c71f3195b5683b9553209a82de30c40d9f179510c4789d99dff13a45a56e AS builder
WORKDIR /app
COPY gleam.toml manifest.toml ./
RUN gleam deps download
COPY src ./src
COPY README.md LICENSE ./
RUN gleam export escript

FROM erlang:29.1.2-slim@sha256:120ef68687ba6baee90e3c853192e2671c82ceb08ca8607a2311cac15d28f076
COPY --from=builder --chmod=0555 /app/quorumfold /opt/quorumfold
USER 65532:65532
ENTRYPOINT ["escript", "/opt/quorumfold"]
CMD ["--help"]
