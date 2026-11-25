# ==============================================================================
# WONDERLAND PLATFORM — wonderland-slim Base Image
# ==============================================================================

FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    zsh \
    python3 \
    python3-pip \
    python3-venv \
    git \
    curl \
    util-linux \
    iproute2 \
    procps \
    rsync \
    jq \
    && rm -rf /var/lib/apt/lists/*

ENV AURA_PRIMARY_ACCENT="#B00040"
ENV AURA_PALETTE_VIOLET="#AA00FF"
ENV AURA_PALETTE_GREEN="#00FF66"
ENV AURA_PALETTE_BLUE="#00F0FF"
ENV AURA_PALETTE_DARK="#05070A"
ENV TERM="xterm-256color"

RUN groupadd -g 1000 wonderland && \
    useradd -u 1000 -g wonderland -m -s /bin/zsh wonderland && \
    mkdir -p /opt/wonderland /var/lib/wonderland/crystals /var/lib/wonderland/sparks && \
    chown -R wonderland:wonderland /opt/wonderland /var/lib/wonderland

COPY entrypoint.sh /opt/wonderland/entrypoint.sh
RUN chmod +x /opt/wonderland/entrypoint.sh && \
    chown wonderland:wonderland /opt/wonderland/entrypoint.sh

WORKDIR /opt/wonderland
ENTRYPOINT ["/opt/wonderland/entrypoint.sh"]

# Enforce non-root execution for normal container runs
USER wonderland
