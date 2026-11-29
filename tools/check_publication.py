"""Validate the staged public documentation without reading private workspaces."""

from pathlib import PurePosixPath
import re
import subprocess
import sys
from urllib.parse import unquote

PUBLIC_FILES = {
    ".gitignore", ".gitattributes", "README.md", "LICENSE", "CONTRIBUTING.md",
    "SECURITY.md", "docs/STATUS.md", "docs/GETTING-STARTED.md",
    "docs/ARCHITECTURE.md", "docs/HARDWARE.md", "docs/ROADMAP.md", "docs/LESSONS.md",
    "docs/HANDOFF.md", "docs/SOURCES.md", "docs/PUBLICATION.md",
    "tools/check_publication.py", "tools/install.py", "tools/backup.py", ".github/workflows/publication.yml",
    "docs/HOWTO-HARDWARE.md",
    "device/rosemary/bluetooth/build-modules.sh", "device/rosemary/bluetooth/no-sync-train.patch",
}
# Russian mirror of every English page
PUBLIC_FILES |= {"README.ru.md"} | {"docs/ru/" + name + ".md" for name in (
    "STATUS", "GETTING-STARTED", "ARCHITECTURE", "HARDWARE", "ROADMAP", "LESSONS",
    "HANDOFF", "SOURCES", "PUBLICATION", "HOWTO-HARDWARE", "CONTRIBUTING", "SECURITY")}
# the only binary files: README pictures, WebP without EXIF or XMP metadata
IMAGES = {"docs/images/phone-screens.webp"}
PUBLIC_FILES |= IMAGES
# kernel configuration, base layer patches and their license texts
PUBLIC_FILES |= {
    "LICENSES/GPL-2.0.txt",
    "LICENSES/GPL-3.0.txt",
    "base/config/10-first-ui.conf",
    "base/config/fstab.rosemary",
    "base/config/lxc-first-ui.conf",
    "base/config/lxc-pocojban-first-ui.apparmor",
    "base/config/mount-android-partitions-first-ui.conf",
    "base/config/mount-android-vendor-first.service",
    "base/lxc/0200-lxc-apparmor-integer-enabled.patch",
    "base/patches/0001-restrict-mount-helper.patch",
    "base/patches/0002-restrict-initrd-mounts.patch",
    "base/patches/0003-confine-android-launch.patch",
    "base/patches/lomiri-indicator-network-wlan-fallback.patch",
    "base/patches/v2raya-2.5.16-tun-dns.patch",
    "docs/BASE.md",
    "docs/ru/BASE.md",
    "kernel/fragments/build-ui.config",
    "kernel/fragments/first-ui.config",
    "kernel/fragments/halium.config",
    "kernel/fragments/ui-security.config",
    "kernel/rosemary-4.19.325.config",
}
LARGE = {"kernel/rosemary-4.19.325.config"}  # allowed above the size limit
PUBLIC_FILES |= {"device/rosemary/runtime/" + name for name in (
    "hardware-boot.sh",
    "pocojban-hardware.service",
    "sensors-bringup.sh",
    "modem-bringup.sh",
    "patch-tinyalsa.py",
    "patch-audio-device.py",
    "audio-bringup.sh",
    "bt-bringup.sh",
    "gps-bringup.sh",
    "media-bringup.sh",
    "camera-bringup.sh",
    "camera-check.sh",
    "tee-bringup.sh",
    "kmsg-keep.py",
    "tee-guard.inc",
    "torch-bringup.sh",
    "torch-bridge.py",
    "vibrator-bringup.sh",
    "apps-bringup.sh",
    "autosleep.py",
    "drain-log.py",
    "sensor-check.sh",
    "gps-check.sh",
    "aa-label-service.py",
    "pocojban-aa-label.service",
    "media-hub-aa-label.conf",
    "micshm-buffer.py",
    "patch-audioclient.py",
    "patch-powerhal.py",
    "mp4-tracks.py",
    "core-backtrace.py",
    "boot-trim.sh",
    "early-adb.sh",
    "pocojban-early-adb.service",
    "adb-replug.sh",
    "pocojban-adb-replug.service",
    "fuelgauged-service.sh",
    "pocojban-fuelgauge.service",
)}

# Scripts that run on the phone, and the guide to them, name paths on the phone.
# For these only workstation paths are rejected.
DEVICE_PATH = re.compile(
    r"\b[A-Za-z]:[\\/]|/mnt/[a-z]/|/U[s]ers/|/h[o]me/(?!phablet\b)[a-z]|\\{2}[A-Za-z0-9_.-]+\\|file:[/]{2}",
    re.IGNORECASE,
)

PATTERNS = {
    "host-path": re.compile(
        r"\b[A-Za-z]:[\\/]|/(?:mnt/[a-z]|Users|home|srv|media|run/user|tmp|root|opt|workspace|var/tmp)/"
        r"|\\{2}[A-Za-z0-9_.-]+\\|file:[/]{2}",
        re.IGNORECASE,
    ),
    "github-token": re.compile(r"gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{50,}"),
    "api-token": re.compile(r"sk-proj-[A-Za-z0-9_-]{40,}|AIza[0-9A-Za-z_-]{35}"),
    "private-key": re.compile(r"-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY-----"),
    "proxy-uri": re.compile(r"(?:vless|vmess|trojan|ss)://", re.IGNORECASE),
    "subscription": re.compile(r"https?://[^\s<>]+/(?:api/v\d+/)?sub/[^\s<>]+"),
    "url-credentials": re.compile(r"https?://[^\s/@]+:[^\s/@]+@"),
    "mac-address": re.compile(r"\b(?:[0-9a-f]{2}:){5}[0-9a-f]{2}\b", re.IGNORECASE),
}


def git(*args):
    return subprocess.check_output(["git", *args])


def validate():
    rows = git("ls-files", "--stage", "-z").split(b"\0")
    entries = []
    for row in filter(None, rows):
        metadata, path = row.split(b"\t", 1)
        mode, oid, stage = metadata.decode("ascii").split()
        entries.append((path.decode("utf-8"), mode, oid, stage))
    paths = {row[0] for row in entries}
    errors = []
    for path in sorted(paths - PUBLIC_FILES):
        errors.append(f"Unexpected tracked file: {path}")
    for path in sorted(PUBLIC_FILES - paths):
        errors.append(f"Missing public file: {path}")
    for path, mode, oid, stage in entries:
        if mode != "100644" or stage != "0":
            errors.append(f"Unsupported Git entry: {path}")
            continue
        if path not in PUBLIC_FILES:
            continue
        size = int(git("cat-file", "-s", oid))
        if size > (256 if path in LARGE else 128) * 1024:
            errors.append(f"Oversized public file: {path}")
            continue
        raw = git("cat-file", "blob", oid)
        if path in IMAGES:
            if raw[:4] != b"RIFF" or raw[8:12] != b"WEBP" or b"EXIF" in raw or b"XMP " in raw:
                errors.append(f"Image is not a small clean WebP: {path}")
            continue
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError:
            errors.append(f"Non-UTF-8 file: {path}")
            continue
        # damaged text: control characters or the replacement character
        if re.search("[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f\ufffd]", text):
            errors.append(f"Damaged characters: {path}")
        on_device = path.startswith(("device/", "base/", "kernel/")) or path in (
            "docs/HOWTO-HARDWARE.md", "docs/ru/HOWTO-HARDWARE.md", "tools/install.py")
        for label, pattern in PATTERNS.items():
            if label == "host-path" and on_device:
                pattern = DEVICE_PATH
            if pattern.search(text):
                errors.append(f"Rejected {label}: {path}")
        if not path.endswith(".md"):
            continue
        for target in re.findall(r"\]\(([^)]+)\)", text):
            target = target.strip("<>")
            if target.startswith(("https://", "#")):
                continue
            if ":" in target or target.startswith("/"):
                errors.append(f"Unsupported link: {path}")
                continue
            target = unquote(target.split("#", 1)[0])
            parts = list(PurePosixPath(path).parent.parts)
            for part in PurePosixPath(target).parts:
                if part == "..":
                    if not parts:
                        errors.append(f"Escaping link: {path}")
                        break
                    parts.pop()
                elif part != ".":
                    parts.append(part)
            else:
                if "/".join(parts) not in paths:
                    errors.append(f"Missing link target in: {path}")
    return errors


if __name__ == "__main__":
    try:
        failures = validate()
    except (OSError, ValueError, subprocess.CalledProcessError):
        sys.exit("Publication check could not inspect the Git index")
    if failures:
        sys.exit("\n".join(failures))
    print(f"Public content verified: {len(PUBLIC_FILES)} explicitly allowed files")
