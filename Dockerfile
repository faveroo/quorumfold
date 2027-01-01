FROM ghcr.io/gleam-lang/gleam:v1.20.0-erlang@sha256:4c375af98bf86b796234bf491f7f15a1064da8ea68f72784df8dc3ff6c95884e AS builder
WORKDIR /app
COPY gleam.toml manifest.toml ./
RUN gleam deps download
COPY src ./src
COPY README.md LICENSE NOTICE ./
RUN gleam export escript

FROM erlang:29.2-alpine@sha256:735d4cac5b1e8c6e048a3de69ccdea36d6e35c0683ae0a2de05cb40d3725422a
## Preserve the patched minimum while allowing Alpine security revisions to rotate.
RUN apk add --no-cache --upgrade 'busybox>=1.37.0-r35' 'busybox-binsh>=1.37.0-r35' 'ssl_client>=1.37.0-r35'
COPY --from=builder --chmod=0555 /app/quorumfold /opt/quorumfold
COPY --from=builder /app/LICENSE /app/NOTICE /usr/share/doc/quorumfold/
USER 65532:65532
ENTRYPOINT ["escript", "/opt/quorumfold"]
CMD ["--help"]
