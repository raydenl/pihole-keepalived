#!/bin/sh
set -eu

# --- unbound (recursive, validating resolver on loopback) --------------------
# Config is bind-mounted at /etc/unbound/unbound.conf (like keepalived.conf).
if [ -r /etc/unbound/unbound.conf ]; then
    mkdir -p /var/lib/unbound
    # Refresh the DNSSEC root trust anchor when the network allows it.
    # On failure we carry on: an anchor baked at build time (below) is used.
    unbound-anchor -a /var/lib/unbound/root.key >/dev/null 2>&1 || true

    echo "  [i] Starting Unbound"
    /usr/sbin/unbound -d -c /etc/unbound/unbound.conf &
    UNBOUND_PID=$!

    # Background watcher that kills container if unbound dies
    (
        wait "$UNBOUND_PID"
        echo "  [!] ERROR: Unbound exited unexpectedly."
        kill 1   # kill container
    ) &
else
    echo "  [!] WARN: /etc/unbound/unbound.conf not found - running without local resolver"
    echo "  [!] WARN: FTL upstream must point at a working resolver"
fi

# --- keepalived -------------------------------------------------------------
if [ ! -r /etc/keepalived/keepalived.conf ]; then
    echo "  [!] ERROR: /etc/keepalived/keepalived.conf not found - keepalived not started."
    echo "  [!] ERROR: the VIP will not be managed by this node."
else
    echo "  [i] Starting Keepalived"
    /usr/sbin/keepalived --dont-fork --log-console &
    KEEPALIVED_PID=$!

    # Background watcher that kills container if keepalived dies
    (
        wait "$KEEPALIVED_PID"
        echo "  [!] ERROR: Keepalived exited unexpectedly."
        kill 1   # kill container
    ) &
    echo "  [i] Keepalived started with PID $KEEPALIVED_PID"
fi

exec /usr/bin/start.sh
