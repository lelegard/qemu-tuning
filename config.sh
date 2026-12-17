# Must be sourced from boot and test scripts

# Exit calling script with error message.
error() { echo >&2 "$*"; exit 1; }

# NAME must be one of loongarch64, riscv64, s390x.
if [[ -z $NAME ]]; then
    # Caller script must be boot-NAME.sh, test-NAME.sh, etc.
    NAME=$(basename $0 .sh)
    [[ $NAME != *?-?* ]] && error "script name must be xxx-NAME.sh or define NAME"
    NAME=${NAME/*-}
fi

# List of short aliases for names.
declare -A ALIASES
ALIASES[l]=loongarch64
ALIASES[r]=riscv64
ALIASES[s]=s390x

# Resolve abbreviation, if any.
[[ -n ${ALIASES[$NAME]} ]] && NAME=${ALIASES[$NAME]}

# All defined ssh ports.
declare -A ALL_SSHPORTS
ALL_SSHPORTS[loongarch64]=2201
ALL_SSHPORTS[riscv64]=2202
ALL_SSHPORTS[s390x]=2203

# SSH port for this VM.
SSHPORT=${ALL_SSHPORTS[$NAME]}
[[ -z $SSHPORT ]] && error "unknown vm '$NAME'"

# CPU and memory configuration.
CPUS=8
MEMGB=8

# Common QEMU parameters.
QEMU=(qemu-system-$NAME
      -smp $CPUS
      -m ${MEMGB}G
      -nographic
      -accel tcg,tb-size=2048
      -monitor unix:/tmp/qemu-$NAME.sock,server=on,wait=off
      -netdev user,id=net0,hostfwd=tcp::$SSHPORT-:22
      -device virtio-net,netdev=net0)
