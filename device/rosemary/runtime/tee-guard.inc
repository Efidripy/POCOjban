TEE_RC = ('microtrust.rc', '879bce03a1412308e56e028fd5b8ad2f84d6a60adf1b1e2dcb9edde4350c586d')
# No RPMB node on purpose: the TEE must not be able to write that area.
TEE_DEVICES = ('/dev/isee_tee0', '/dev/teei_client', '/dev/teei_config', '/dev/teei_fp',
               '/dev/tz_vfs', '/dev/ut_keymaster')
# /run is noexec, so LXC runs the hook through sh.
TEE_HOOK = Path('/run/pocojban-tee-nodes.sh')


def tee_hook(devices, nodes):
    """Mount hook: the container ueventd makes no TEE nodes. It must never fail the start."""
    rows = ' '.join(f'"{os.path.basename(path)} {os.major(node.st_rdev)} {os.minor(node.st_rdev)}"'
                    for path, node in zip(devices, nodes))
    return '\n'.join((
        '[ -n "${LXC_ROOTFS_MOUNT:-}" ] || exit 0',
        f'for row in {rows}; do',
        '    set -- $row',
        '    node="$LXC_ROOTFS_MOUNT/dev/$1"',
        '    { [ -e "$node" ] || mknod "$node" c "$2" "$3"; } && chown 1000:1000 "$node" && chmod 660 "$node"',
        'done',
        'exit 0', ''))


def tee_policy(sources):
    return f'lxc.hook.mount = /bin/sh {TEE_HOOK.as_posix()}\n' if TEE_RC[0] in sources else ''


def add_tee(rules, sources, devices=TEE_DEVICES, init=Path('/android/vendor/etc/init'), hook=TEE_HOOK):
    """Let Android init start the TEE; skip it, never refuse the boot, if anything differs."""
    try:
        nodes = [os.stat(path) for path in devices]
        data = (init / TEE_RC[0]).read_bytes()
        if not all(stat.S_ISCHR(node.st_mode) for node in nodes) or hashlib.sha256(data).hexdigest() != TEE_RC[1]:
            raise ValueError('TEE device or init source differs')
        hook.write_text(tee_hook(devices, nodes))
    except (OSError, ValueError) as error:
        print(f'First-UI without TEE: {error}', file=sys.stderr)
        return rules
    sources[TEE_RC[0]] = data
    return sorted({*rules, *(f'c {os.major(node.st_rdev)}:{os.minor(node.st_rdev)} rwm' for node in nodes)})


