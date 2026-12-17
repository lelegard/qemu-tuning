#!/usr/bin/env bash
NAME=$1; shift
. $(dirname $0)/config.sh

(echo "$*"; sleep 2) | nc -U /tmp/qemu-$NAME.sock
echo
