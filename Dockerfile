ARG PIHOLE_VERSION=latest
ARG PIHOLE_IMAGE=pihole/pihole:${PIHOLE_VERSION}

FROM ${PIHOLE_IMAGE}

# Install keepalived + unbound (recursive, DNSSEC-validating resolver).
# Versions are pinned to an exact upstream release (~X.Y.Z accepts Alpine's -rN);
# the daily cron surfaces new versions instead of silently absorbing them.
ARG KEEPALIVED_VERSION
ARG UNBOUND_VERSION
RUN apk add --no-cache \
        keepalived="~${KEEPALIVED_VERSION}" \
        unbound="~${UNBOUND_VERSION}"

# Health-check script referenced by the keepalived configs
COPY chk_pihole.sh /etc/pihole/chk_pihole.sh
RUN chmod +x /etc/pihole/chk_pihole.sh

# Add config
ARG CONFIG_FILENAME
COPY ${CONFIG_FILENAME}.conf /etc/keepalived/keepalived.conf

# Copy entrypoint in same layer
COPY custom-entrypoint.sh /custom-entrypoint.sh

# Make entrypoint executable
RUN chmod +x /custom-entrypoint.sh

# unbound: config is bind-mounted at runtime (/etc/unbound/unbound.conf),
# exactly like /etc/keepalived/keepalived.conf. The DNSSEC root anchor is
# baked in so validation works even when the network is down at start.
RUN mkdir -p /var/lib/unbound /etc/unbound /usr/share/unbound
COPY root.key /usr/share/unbound/root.key
RUN chmod 644 /usr/share/unbound/root.key

# Default upstream for FTL: the local resolver only.
# Override in the stack if a fallback upstream is wanted.
ENV FTLCONF_dns_upstreams=127.0.0.1#5335

EXPOSE 53 53/udp 80 443 5335

ENTRYPOINT ["/custom-entrypoint.sh"]
