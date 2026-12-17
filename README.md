# QEMU Benchmarking and Tuning

**Contents:**

* [Configuration](#configuration)
  * [Host system](#host-system)
  * [Virtual machines](#virtual-machines)
  * [Virtual machines locations](#virtual-machines-locations)
  * [Disabling user-mode ASLR](#disabling-user-mode-aslr)
* [QEMU tiny code generator (tcg)](#qemu-tiny-code-generator-tcg)
* [Utility scripts](#utility-scripts)
  * [Common configuration](#common-configuration)
  * [Booting a virtual machine](#booting-a-virtual-machine)
  * [Run a command on a virtual machine](#run-a-command-on-a-virtual-machine)
  * [Run a QEMU monitor command](#run-a-qemu-monitor-command)
  * [Measure a test build on a virtual machine](#measure-a-test-build-on-a-virtual-machine)

This project contains a few results of QEMU benchmarking and tuning.

The purpose of the QEMU virtual machines is building and testing the open source software
[TSDuck](https://github.com/tsduck/tsduck). Therefore, most benchmarks focus on the build
of `libtscore`, one of the libraries of the TSDuck project.

The emulated architectures are `riscv64`, `loongarch64`, `s390x`.

Intel x64 and Arm64 are not targetted because native hardware is widely available (Intel PC
and Apple Mac).

The architecture `s390x` is especially interesting because it is one of the last big-endian
architectures which is still well-maintained by Linux distros. Other traditionally big-endian
architectures are mixed architectures and only their little-endian configuration remains
actively maintained by the main Linux distros. Testing software on a big-endian architecture
is important to detect potential data serialization issues.

Initially, the execution time on `s390x` is 6 times slower than on `riscv64`, and 15 times
slower than on `loongarch64`. Therefore, some benchmarking, analysis, and tuning were necessary.

## Configuration

### Host system

- Hardware: Apple iMac M3 with 8 CPU (4 P-core, 4 E-core) and 24 GB memory
- Operating system: macOS 27.2.1
- Qemu: QEMU version 11.1.4, as installed from Homebrew.

### Virtual machines

|          | Host               | loongarch64 | riscv64      | s390x        |
| -------- | ------------------ | ----------- | ------------ | ------------ |
| CPU      | 8-core Apple M3    | 8 vCPU      | 8 vCPU       | 8 vCPU       |
| Memory   | 24 GB              | 8 GB        | 8 GB         | 8 GB         |
| OS       | macOS 27.2.1       | Debian 13   | Ubuntu 26.04 | Ubuntu 26.04 |
| Compiler | Apple clang 21.0.0 | gcc 14.2.0  | gcc 15.2.0   | gcc 15.2.0   |

Note: there is no generally available version of Ubuntu for `loongarch64`.

We verified that, in all configurations, the 8 CPU of the host are 100% used during
the build command. Therefore, each vCPU of a guest is mapped to a CPU of the host.

### Virtual machines locations

The installation of Linux on the various virtual machines is beyond the scope of
this project. My personal experience of these installations are described in the
following Gists:

- longarch64: https://gist.github.com/lelegard/0a3cc342a5194d4bccd006b6eb0fff11
- riscv64: https://gist.github.com/lelegard/f77c04f62c65aa54a5b432c254dca3f8
- s390x: https://gist.github.com/lelegard/fff513ca95872b292538b9a9dfb16293

In these tests, we assume that the virtual machines are installed in `$HOME/vm`,
in subdirectories `longarch64`, `riscv64`, `s390x`.

The required files depend on the architecture:

|               | loongarch64 | riscv64    | s390x      |
| ------------- | ----------- | ---------- | ---------- |
| Main disk     | disk.qcow2  | disk.qcow2 | disk.qcow2 |
| Boot code     | QEMU_EFI.fd | uboot.elf  |            |
| EFI variables | efivars.fd  |            |            |

### Disabling user-mode ASLR

By default, Linux uses Address Space Layout Randomization (ASLR) in all processes.
This is a security counter-measure to mitigate malware injection.

In a QEMU VM, the same code (the compiler for instance) is executed a large number
of times, including in parallel processes. The QEMU tcg translates that code each
time. As an unproven assumption, we may consider that ASLR can prevent the reuse
of tcg-generated code in different processes. In that case, retranslating the code
in every instance is costly. Therefore, we disable ASLR in all VM. It may not improve
the performances but it will not hurt (we choose to ignore the security aspect of ASLR).

KASLR is the kernel counterpart of ASLR. However, there is only one instance of the
kernel. Therefore, the unproven assumption about user-mode ASLR does not apply.

Permanently disabling ASLR from the root account:
~~~
echo 'kernel.randomize_va_space = 0' >/etc/sysctl.d/90-no-aslr.conf
sysctl --system
~~~

## QEMU tiny code generator (tcg)

In emulated targets, QEMU embeds a just-in-time (jit) compiler which translates
the instructions of the target in native instructions. In QEMU, this jit compiler
is named "tiny code generator" (tcg).

By default, the translated code cache is 1 GB on our host. To reduce eviction of
generated code from the cache, we increase this size to 2 GB. The corresponding
QEMU option is `-accel tcg,tb-size=2048` (the specified size is in MB).

During execution of the VM, it is possible to view the statistics of the tcg using
the QEMU monitor command `info jit`. We can see the impact of `tb-size` on the line
"gen code size" which indicates the current/max values of the code cache.

There are several ways to enter the QEMU monitor:

- By default, from the terminal which runs QEMU (VM boot commmand), use sequence
  "Ctrl-A C" to switch back and forth between the virtual machine and the qemu monitor.
- Expose the QEMU monitor command line through a socket, UNIX or TCP, using the QEMU
  option `-monitor unix:/tmp/qemu.sock,server=on,wait=off` (UNIX socket `/tmp/qemu.sock`)
  or `-monitor tcp:127.0.0.1:4444,server=on,wait=off` (TCP socket on port 4444).

In these tests, we will use a UNIX socket so that the host can run in sequence:

- Collect `info jit` before the build.
- Run the build command through `ssh`.
- Collect `info jit` after the build.

Getting the output of the QEMU monitor is done as follows:
~~~
(echo "info jit"; sleep 2) | nc -U /tmp/qemu.sock
~~~
Note: the `sleep 2` is used to make sure that `nc` can grab all output of the command.

Sample output:
~~~
Translation buffer state:
gen code size       728246184/2146369536
TB count            1216595
TB avg target size  12 max=1550 bytes
TB avg host size    291 bytes (expansion ratio: 24.2)
cross page TB count 1594 (0%)
direct jump count   346572 (28%) (2 jumps=292342 24%)
TB hash buckets     235725/262144 (89.92% head buckets used)
TB hash occupancy   51.62% avg chain occ. Histogram: [0,10)%|▃ ▇  █▂▆▁▄|[90,100]%
TB hash avg chain   1.092 buckets. Histogram: 1|█▁▁▁|4

Statistics:
TB flush count      1
TB invalidate count 2721726
TLB full flushes    0
TLB partial flushes 931182
TLB elided flushes  10790930
~~~

First, note a confusing set of acronyms, especially when you are familiar with CPU
architectures, where TB and TLB have different interpretations:

- TB means "Translation Buffers". They are the memory buffers where the tcg stores the
  translated code from the target architecture to host instructions.
- TLB also means "Translation Buffers" but they are different buffers. They are the
  buffers containing the guest virtual addresses to host address. Somehow, this is a
  software equivalent of the TLB in a CPU.

There is no exact documentation for the output of `info jit`. Here is my interpretation
of the various fields, but this may be vague or incorrect.

- Translation buffer state
  - `gen code size`: used/total bytes of host code currently in all translation buffers,
    out of its total capacity. When it is full, the whole buffer is flushed. In the above
    example, the translated code uses 728 MB for a total of 2 GB (option `tb-size=2048`).
  - `TB count`: number of TBs currently in the use. A TB is a translated sequence of
    guest instructions, normally ending at a branch or a page boundary.
  - `TB avg target size`: average size of the guest code covered by one TB, in bytes.
    The "max" value is the largest TB.
  - `TB avg host size`: average size of the host code generated per TB, in bytes. The
    expansion ratio is host size divided by guest size: how many host bytes are produced
    per guest byte.
  - `cross page TB count`: TBs whose guest code spans two guest pages. These are more
    costly to manage and to invalidate.
  - `direct jump count`: TBs with at least one exit chained directly to another TB, so
    execution goes TB to TB without returning to QEMU's main loop. 2 jumps counts TBs with
    both exits chained. Higher is better (?)
  - `TB hash buckets`: head buckets in use out of the total, in the hash table used to
    look up a TB by guest address.
  - `TB hash occupancy`: average fill rate of the hash chains, with a histogram of occupancy.
  - `TB hash avg chain`: average number of buckets per chain, with a histogram of chain
    lengths. Values close to 1 mean fast lookups.

- Statistics
  - `TB flush count`: number of times the whole translation buffer was emptied, typically
    because it was full. Every flush forces all code to be retranslated.
  - `TB invalidate count`: number of individual TBs discarded, typically because the guest
    wrote to a page containing translated code, or because the page mapping changed.
  - `TLB full flushes`: number of complete flushes of QEMU's software TLB, the cache of
    guest-virtual to host address translations.
  - `TLB partial flushes`: flushes of only some pages or address ranges of that TLB.
  - `TLB elided flushes`: flush requests skipped because they were unnecessary.

## Utility scripts

### Common configuration

This project contains several scripts. The file named `config.sh` should be sourced
(bash command `.` or `source`) from all other scripts. It defines the common parameters
for all virtual machines (including the common parts of the QEMU command), and the local
ports which are forwarded to the SSH server of the various virtual machines.

### Booting a virtual machine

The virtual machines are booted with the following scripts:

- `boot-loongarch64.sh`
- `boot-riscv64.sh`
- `boot-s390x.sh`

### Run a command on a virtual machine

The script `ssh.sh` runs a command on one virtual machine. It first argument must
be one of `longarch64`, `riscv64`, `s390x`.

~~~
$ ./ssh.sh loongarch64 uname -a
Linux vmloong64 6.12.122+deb13-loong64 #1 SMP Debian 6.12.122-1 (2026-12-15) loongarch64 GNU/Linux
$ ./ssh.sh riscv64 uname -a
Linux vmriscv 7.0.0-43-generic #43.1-Ubuntu SMP PREEMPT_DYNAMIC Fri Oct 30 12:47:13 UTC 2026 riscv64 GNU/Linux
$ ./ssh.sh s390x uname -a
Linux vms390x 7.0.0-48-generic #48-Ubuntu SMP PREEMPT Wed Dec  2 12:57:19 UTC 2026 s390x GNU/Linux
~~~

For convenience, the abbreviations `l`, `r`, `s` can be used.

~~~
$ ./ssh.sh l uname -a
Linux vmloong64 6.12.122+deb13-loong64 #1 SMP Debian 6.12.122-1 (2026-12-15) loongarch64 GNU/Linux
$ ./ssh.sh r uname -a
Linux vmriscv 7.0.0-43-generic #43.1-Ubuntu SMP PREEMPT_DYNAMIC Fri Oct 30 12:47:13 UTC 2026 riscv64 GNU/Linux
$ ./ssh.sh s uname -a
Linux vms390x 7.0.0-48-generic #48-Ubuntu SMP PREEMPT Wed Dec  2 12:57:19 UTC 2026 s390x GNU/Linux
~~~

### Run a QEMU monitor command

The script `qemu-monitor.sh` is the counterpart of `ssh.sh` to send a command
to the QEMU monitor of one virtual machine. The abbreviations `l`, `r`, `s`
can also be used.

~~~
$ ./qemu-monitor.sh longarch64 info jit
QEMU 11.1.4 monitor - type 'help' for more information
(qemu) info jit
Accelerator settings:
one-insn-per-tb: off

Translation buffer state:
gen code size       895269288/2146369536
TB count            1437153
TB avg target size  19 max=2048 bytes
TB avg host size    283 bytes (expansion ratio: 14.8)
cross page TB count 0 (0%)
direct jump count   872068 (60%) (2 jumps=746545 51%)
TB hash buckets     466409/524288 (88.96% head buckets used)
TB hash occupancy   49.90% avg chain occ. Histogram: [0,10)%|▃ ▇▁ █▂▆▁▃|[90,100]%
TB hash avg chain   1.086 buckets. Histogram: 1|█▁▁|3

Statistics:
TB flush count      0
TB invalidate count 282239
TLB full flushes    0
TLB partial flushes 20307
TLB elided flushes  113725
~~~

### Measure a test build on a virtual machine

The script `test-build.sh` runs a test sequence on a virtual machine. It stores
the results in the subdirectory `results`:

- Cleanup the build directory on the VM.
- Get a snapshot of `info jit` before the build (output in `results/test-NAME.jit.1.txt`).
- Build the `libtscore` library on the VM (time output in `results/test-NAME.build.txt`).
- Get a snapshot of `info jit` after the build (output in `results/test-NAME.jit.2.txt`).

A full log of the build is saved for debug purpose in `results/test-NAME.build.tmp`
but this file is not saved in the git repository.