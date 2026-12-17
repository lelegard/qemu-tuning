#!/usr/bin/env bash
. $(dirname $0)/config.sh
cd $HOME/vm/$NAME
exec "${QEMU[@]}" \
  -machine s390-ccw-virtio -cpu max,zpci=on \
  -drive file=disk.qcow2,format=qcow2,if=none,id=drive-virtio-disk0 \
  -device virtio-blk-ccw,devno=fe.0.0002,drive=drive-virtio-disk0,bootindex=1
