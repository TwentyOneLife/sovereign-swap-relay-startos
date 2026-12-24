# Builds sovereign-swap-relay from source, pinned by commit, so nothing is downloaded at install
# time that would need verifying, and the whole chain from source to running relay stays auditable.
# rust:1-slim-bookworm pinned by digest (reproducibility; Dependabot follows the tag beside it).
FROM rust@sha256:d8efef4176c256ac3b3a94cb964ce570e37906df5a818b4e8a0993a886b5932f AS builder

ARG SWAP_REPO=https://github.com/TwentyOneLife/sovereign-swap.git
# Pinned to a commit, never a branch: a moving ref would make the image unreproducible.
ARG SWAP_REF=v0.6.20

RUN apt-get -qq update \
 && DEBIAN_FRONTEND=noninteractive apt-get -qq install -y --no-install-recommends \
      ca-certificates git \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /build
RUN git clone "$SWAP_REPO" src && cd src && git checkout "$SWAP_REF"
RUN cd src && cargo build --locked --release --bin sovereign-swap-relay

FROM debian:bookworm-slim@sha256:40b107342c492725bc7aacbe93a49945445191ae364184a6d24fedb28172f6f7 AS final
RUN apt-get -qq update \
 && DEBIAN_FRONTEND=noninteractive apt-get -qq install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*
COPY --from=builder /build/src/target/release/sovereign-swap-relay /usr/local/bin/sovereign-swap-relay
WORKDIR /mnt/relay
STOPSIGNAL SIGTERM
