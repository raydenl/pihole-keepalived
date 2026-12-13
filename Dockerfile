ARG PIHOLE_VERSION=latest
ARG PIHOLE_IMAGE=pihole/pihole:${PIHOLE_VERSION}

FROM ${PIHOLE_IMAGE}

# Install keepalived + unbound (recursive, DNSSEC-validating resolver)
ARG KEEPALIVED_VERSION
ARG UNBOUND_VERSION
RUN apk add --no-cache keepalived=~${KEEPALIVED_VERSION} unbound${UNBOUND_VERSION:+=~${UNBOUND_VERSION}}

# Add config
ARG CONFIG_FILENAME
COPY ${CONFIG_FILENAME}.conf /etc/keepalived/keepalived.conf

# Copy entrypoint in same layer
COPY custom-entrypoint.sh /custom-entrypoint.sh

# Make entrypoint executable
RUN chmod +x /custom-entrypoint.sh

# unbound: config is bind-mounted at runtime (/etc/unbound/unbound.conf),
# exactly like /etc/keepalived/keepalived.conf
RUN mkdir -p /var/lib/unbound /etc/unbound

# Default upstream for FTL: the local resolver only
ENV FTLCONF_dns_upstreams=127.0.0.1#5335

EXPOSE 53 53/udp 80 443

ENTRYPOINT ["/custom-entrypoint.sh"]
