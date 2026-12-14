FROM --platform=$BUILDPLATFORM rust:1-trixie AS builder

ARG CARGO_PROFILE_RELEASE_LTO=false
ENV CARGO_PROFILE_RELEASE_LTO=${CARGO_PROFILE_RELEASE_LTO}

ENV CARGO_SOLO_CACHE=/opt/cargo-solo
RUN apt-get update && apt-get install -y --no-install-recommends clang && \
  rm -rf /var/lib/apt/lists/* && \
  cargo install --locked cargo-solo && \
  cargo solo fetch --target x86_64-unknown-linux-musl --target aarch64-unknown-linux-musl

WORKDIR /app
COPY . .
RUN --mount=type=cache,target=/usr/local/cargo/registry --mount=type=cache,target=/app/target \
  cargo solo build -r --target x86_64-unknown-linux-musl --target aarch64-unknown-linux-musl && \
  mkdir -p /out/linux/ && \
  cp target/x86_64-unknown-linux-musl/release/ogp /out/linux/amd64 && \
  cp target/aarch64-unknown-linux-musl/release/ogp /out/linux/arm64

FROM alpine:latest AS runtime
LABEL org.opencontainers.image.source="https://github.com/vladkens/ogp"

RUN apk add --no-cache ttf-opensans

RUN addgroup -S appgroup && adduser -S appuser -G appgroup
USER appuser

WORKDIR /app
ARG TARGETPLATFORM
COPY --from=builder /out/${TARGETPLATFORM} /app/ogp

ENV HOST=0.0.0.0 PORT=8080
EXPOSE ${PORT}
HEALTHCHECK CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:${PORT}/health || exit 1

CMD ["/app/ogp"]
