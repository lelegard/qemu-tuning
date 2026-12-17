#!/usr/bin/env bash
NAME=$1; shift
. $(dirname $0)/config.sh

ssh -p $SSHPORT 127.0.0.1 "$@"
