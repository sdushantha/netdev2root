# Vulnerable wpa_supplicant lab for netdev2root.
#
# Debian 13 (trixie), pinned to an immutable snapshot from 2026-01-01,
# before the trixie-security fix. The snapshot provides the vulnerable
# wpa_supplicant 2:2.10-24 (no -x option).
FROM debian:13-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

ENV DEBIAN_FRONTEND=noninteractive
ARG DEBIAN_SNAPSHOT=20260101T000000Z

# ca-certificates is needed for the HTTPS snapshot source.
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Keep the live Debian 13 sources for the other packages; add the snapshot
# only to get the vulnerable wpa_supplicant version.
RUN printf 'deb [check-valid-until=no] https://snapshot.debian.org/archive/debian/%s trixie main\n' "$DEBIAN_SNAPSHOT" > /etc/apt/sources.list.d/snapshot.list \
    && apt-get -o Acquire::Check-Valid-Until=false update \
    && apt-get install -y --no-install-recommends \
        wpasupplicant=2:2.10-24 \
        dbus \
        systemd \
        sudo \
        gzip \
        iproute2 \
        procps \
        mawk \
        util-linux \
        coreutils \
        grep \
        sed \
    && rm -rf /var/lib/apt/lists/*

# netdev group + unprivileged user (the attacker).
RUN groupadd -f netdev \
    && useradd -m -s /bin/bash -G netdev user

# The PoC.
COPY netdev2root.sh /home/user/netdev2root.sh
RUN chmod 0755 /home/user/netdev2root.sh \
    && chown user:user /home/user/netdev2root.sh

COPY lab/entrypoint.sh /entrypoint.sh
RUN chmod 0755 /entrypoint.sh

WORKDIR /home/user
ENTRYPOINT ["/entrypoint.sh"]
