**English** · [Русский](ru/PUBLICATION.md)

# Public repository policy

Every page exists in English (primary) and in Russian under `docs/ru/`; both are changed together. The only binary file is the README picture in `docs/images/`: WebP without EXIF or XMP metadata. The logo badges in the README are loaded from shields.io, not stored here.

## Public contents

The release contains documentation, the license, a contents check and hardware adaptation scripts in `device/rosemary/`. Of the base layer, `kernel/` and `base/` hold the kernel configuration, patches and container settings (see [base layer](BASE.md)); boot image builders and rootfs installation have not been published. Phone paths themselves are permitted in `device/` and the [guide](HOWTO-HARDWARE.md); workstation paths are still rejected. The kernel patch in `device/rosemary/bluetooth/` is distributed under GPL-2.0, like the Linux kernel.

Internal test receipts, full logs, agent directories, original conversations, personal notes, absolute workstation paths, backups, firmware, vendor blobs, identifiers and VPN settings are not published.

## Two levels of control

1. `.gitignore` ignores everything except explicitly listed public files. Creating a new document in an allowed directory does not in itself permit its publication.
2. `tools/check_publication.py` checks the exact list of Git files, object types, size, absence of binary content, local path and secret patterns, and local Markdown links. The same check runs in GitHub Actions.

`.gitignore` does not protect an already tracked file and does not prevent forced addition. Therefore, staged file contents must be checked before committing. CI serves as an additional check after push; it cannot recall data already sent.

## Check before committing

Git and Python 3.12 or newer are required. After deliberately staging the changed public files:

```sh
git diff --cached --stat
git diff --cached
python tools/check_publication.py
```

The check reads the contents of the Git index, meaning the exact commit being prepared. Do not change staged files after the check without running it again.

Adding a new public file requires updating both `.gitignore` and the `PUBLIC_FILES` list in the check. This is a reason to read the entire file separately and make sure it is needed by an external reader. Do not weaken the rules for automatic export of the working tree.

## Limits of the checks

Searching for known patterns does not guarantee that every secret will be found. A person must review the meaning and origin of every published item. Large dumps and local history cannot be considered safe merely because a token search found nothing.

If sensitive data has been published, deleting the repository does not guarantee deletion of third-party copies or caches. Credentials must be replaced after a confirmed leak.
