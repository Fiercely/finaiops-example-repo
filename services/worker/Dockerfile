FROM rust:1.78-alpine AS builder
WORKDIR /app

RUN apk add --no-cache musl-dev

COPY Cargo.toml Cargo.toml
COPY src src
RUN cargo build --release

FROM alpine:3.20
WORKDIR /app

RUN addgroup -S app && adduser -S app -G app
COPY --from=builder /app/target/release/finops-worker /usr/local/bin/finops-worker

USER app
ENTRYPOINT ["/usr/local/bin/finops-worker"]
