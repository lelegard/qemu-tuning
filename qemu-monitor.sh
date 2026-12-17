#!/usr/bin/env bash
NAME=$1
shift
. $(dirname $0)/config.sh
ssh -p $SSHPORT 127.0.0.1 "$@"
(echo "$*"; sleep 2) | nc -U /tmp/qemu-$NAME.sock
