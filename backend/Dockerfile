# Stage 1: Build ultra-lightweight release binary
FROM rust:1-bookworm AS builder
WORKDIR /app

COPY Cargo.toml Cargo.lock ./
RUN mkdir src && echo "fn main() {}" > src/main.rs && cargo build --release && rm -rf src

COPY src ./src
RUN touch src/main.rs && cargo build --release

# Stage 2: Minimal runtime (~25 MB)
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=builder /app/target/release/hitmeup-backend /usr/local/bin/hitmeup-backend

ENV HOST=0.0.0.0
ENV PORT=8080
EXPOSE 8080
CMD ["hitmeup-backend"]
