#!/usr/bin/env bash
. $(dirname $0)/config.sh
cd $HOME/vm/$NAME
exec "${QEMU[@]}" \
  -machine virt,pflash0=rom,pflash1=efivars -cpu la464 \
  -blockdev node-name=rom,driver=file,read-only=true,filename=QEMU_EFI.fd \
  -blockdev node-name=efivars,driver=file,filename=efivars.fd \
  -drive file=disk.qcow2,format=qcow2,if=virtio
