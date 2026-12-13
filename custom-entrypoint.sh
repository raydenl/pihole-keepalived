#!/bin/sh
set -eu

# --- unbound (recursive, validating resolver on loopback) --------------------
# Config is bind-mounted at /etc/unbound/unbound.conf (like keepalived.conf).
# A DNSSEC root trust anchor is baked into the image at /usr/share/unbound/root.key
# and copied into place on first start, so validation works with no network.
UNBOUND_OK=0

if [ -r /etc/unbound/unbound.conf ]; then
    mkdir -p /var/lib/unbound

    if [ ! -s /var/lib/unbound/root.key ]; then
        cp /usr/share/unbound/root.key /var/lib/unbound/root.key 2>/dev/null || true
    fi
    # Try to refresh the anchor when the network allows it; never block boot.
    unbound-anchor -a /var/lib/unbound/root.key >/dev/null 2>&1 || true

    if [ ! -s /var/lib/unbound/root.key ]; then
        echo "  [!] ERROR: no DNSSEC root trust anchor - refusing to run unbound"
        echo "  [!] ERROR: validation would silently degrade to insecure"
    else
        echo "  [i] Starting Unbound"
        /usr/sbin/unbound -d -c /etc/unbound/unbound.conf &
        UNBOUND_PID=$!

        # Background watcher: kill the container if unbound dies later on
        (
            wait "$UNBOUND_PID"
            echo "  [!] ERROR: Unbound exited unexpectedly."
            kill -TERM 1
        ) &

        # Readiness: wait up to 5s for the resolver to answer
        i=0
        while [ $i -lt 10 ]; do
            if nc -z -w 1 127.0.0.1 5335 2>/dev/null; then
                UNBOUND_OK=1
                echo "  [i] Unbound answering on 127.0.0.1:5335"
                break
            fi
            if ! kill -0 "$UNBOUND_PID" 2>/dev/null; then
                break
            fi
            i=$((i + 1))
            sleep 0.5
        done

        if [ "$UNBOUND_OK" -ne 1 ]; then
            echo "  [!] WARN: Unbound is not answering on 127.0.0.1:5335"
            echo "  [!] WARN: FTL will fall back to its other configured upstreams"
            if kill -0 "$UNBOUND_PID" 2>/dev/null; then
                echo "  [!] WARN: unbound process is alive but not ready - leaving it running"
                UNBOUND_OK=1
            fi
        fi
    fi
else
    echo "  [!] WARN: /etc/unbound/unbound.conf not found - running without local resolver"
    echo "  [!] WARN: FTL upstream must point at a working resolver"
fi

if [ "$UNBOUND_OK" -ne 1 ]; then
    echo "  [i] Continuing without the local resolver"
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
        kill -TERM 1
    ) &
    echo "  [i] Keepalived started with PID $KEEPALIVED_PID"
fi

exec /usr/bin/start.sh
