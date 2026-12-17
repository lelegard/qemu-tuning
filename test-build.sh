#!/usr/bin/env bash
NAME=$1; shift
cd $(dirname $0)
. config.sh

mkdir -p results
./ssh.sh $NAME "make clean -C tsduck"
./qemu-monitor.sh $NAME info jit &>results/test-$NAME.jit.1.txt
./ssh.sh $NAME "time make -j $CPUS -C tsduck/src/libtscore" 2>&1 | tee results/test-$NAME.build.tmp
./qemu-monitor.sh $NAME info jit &>results/test-$NAME.jit.2.txt
tail -3 results/test-$NAME.build.tmp >results/test-$NAME.build.txt
