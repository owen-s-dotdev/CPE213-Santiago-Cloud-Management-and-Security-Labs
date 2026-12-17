#!/usr/bin/env bash
# scale.sh - launch N containers, wait for IPv4, print a name-to-IP table
# Usage:  ./scale.sh N
set -euo pipefail

IMAGE="images:ubuntu/24.04"
TIMEOUT=120   # seconds to wait for each node's IPv4

if [[ $# -ne 1 || ! $1 =~ ^[1-9][0-9]*$ ]]; then
    echo "Usage: $0 N   (N = positive integer)" >&2
    exit 1
fi
N=$1
SECONDS=0

# Launch the instances
for i in $(seq 1 "$N"); do
    incus launch "$IMAGE" "node$i"
done

# Wait until each instance has an IPv4 address on eth0
declare -A IP
for i in $(seq 1 "$N"); do
    name="node$i"
    deadline=$((SECONDS + TIMEOUT))
    while true; do
        ip=$(incus list "^${name}\$" -c 4 --format csv | awk '/eth0/ {gsub(/"/, "", $1); print $1}')
        [[ -n $ip ]] && break
        if (( SECONDS >= deadline )); then
            echo "Timed out waiting for $name" >&2
            exit 1
        fi
        sleep 1
    done
    IP[$name]=$ip
done

# Print the name-to-IP table
printf '\n%-10s %-15s\n' "NAME" "IPV4"
printf '%-10s %-15s\n' "----" "----"
for i in $(seq 1 "$N"); do
    printf '%-10s %-15s\n' "node$i" "${IP[node$i]}"
done

printf '\nLaunched %d instance(s) in %d seconds\n' "$N" "$SECONDS"


printf '\nForce stopping nodes...\n'
for i in $(seq 1 "$N"); do
    incus stop --force "node$i"
    incus delete "node$i"
    echo "node$i stopped"
    echo "node$i deleted"	
done
