#!/bin/sh
# Pi-hole health check for keepalived.
# Queries the local resolver and requires a real answer, so it fails when
# FTL or unbound is broken. Exit 0 = healthy.
ans=$(/usr/bin/dig +short +time=2 +tries=1 @127.0.0.1 example.com A 2>/dev/null)
[ -n "$ans" ] || exit 1
printf '%s\n' "$ans" | grep -qE '^[0-9]{1,3}(\.[0-9]{1,3}){3}$' || exit 1
exit 0
