TEE_RC = ('microtrust.rc', '879bce03a1412308e56e028fd5b8ad2f84d6a60adf1b1e2dcb9edde4350c586d')
# No RPMB node on purpose: the TEE must not be able to write that area.
TEE_DEVICES = ('/dev/isee_tee0', '/dev/teei_client', '/dev/teei_config', '/dev/teei_fp',
               '/dev/tz_vfs', '/dev/ut_keymaster')


def add_tee(rules, sources, devices=TEE_DEVICES, init=Path('/android/vendor/etc/init')):
    """Let Android init start the TEE; skip it, never refuse the boot, if anything differs."""
    try:
        nodes = [os.stat(path) for path in devices]
        data = (init / TEE_RC[0]).read_bytes()
        if not all(stat.S_ISCHR(node.st_mode) for node in nodes) or hashlib.sha256(data).hexdigest() != TEE_RC[1]:
            raise ValueError('TEE device or init source differs')
    except (OSError, ValueError) as error:
        print(f'First-UI without TEE: {error}', file=sys.stderr)
        return rules
    sources[TEE_RC[0]] = data
    return sorted({*rules, *(f'c {os.major(node.st_rdev)}:{os.minor(node.st_rdev)} rwm' for node in nodes)})


