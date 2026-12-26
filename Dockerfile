# ---- Stage 1: build the native Luraph deobfuscator CLI ----
FROM rust:1-bookworm AS native-build
WORKDIR /app
COPY src/native ./src/native
COPY src/resources ./src/resources
WORKDIR /app/src/native
RUN cargo build --release

# ---- Stage 2: build the Discord bot ----
FROM rust:1-bookworm AS bot-build
WORKDIR /app
COPY src/bot ./src/bot
WORKDIR /app/src/bot
RUN cargo build --release

# ---- Stage 3: slim runtime image ----
FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates libssl3 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Patched Luau binaries already checked into the repo (linux-x64 build)
COPY src/bin ./src/bin

# Luau harness + runtime data files (e.g. unicode_data.luau) the CLI
# loads from disk at runtime via DEOB_ROOT — these are NOT compiled
# into the binary, so they must be copied in separately
COPY src/runtime ./src/runtime
COPY src/resources ./src/resources

# Native CLI binary, placed exactly where the bot expects to find it
# (check src/native/Cargo.toml's [package] name if your binary isn't
# actually called "luraph-deob")
COPY --from=native-build /app/src/native/target/release/luraph-deob \
     ./src/native/target/release/luraph-deob

# Bot binary + its config
# (check src/bot/Cargo.toml's [package] name if your binary isn't
# actually called "deob-bot")
COPY --from=bot-build /app/src/bot/target/release/deob-bot ./deob-bot
COPY src/bot/bot.toml ./bot.toml

# Tells the CLI where its home folder is when invoked from elsewhere
ENV DEOB_ROOT=/app
# Fallback for local `docker run` testing; Render overrides this with
# its own PORT value automatically
ENV PORT=10000

EXPOSE 10000
CMD ["./deob-bot"]
