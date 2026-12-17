#!/usr/bin/env bash
. $(dirname $0)/config.sh
cd $HOME/vm/$NAME
exec "${QEMU[@]}" \
  -machine virt -cpu rva23s64 \
  -kernel uboot.elf \
  -drive file=disk.qcow2,format=qcow2,if=virtio \
  -device virtio-rng-pci
