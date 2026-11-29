#!/usr/bin/env python3
"""Read selected phone partitions to local files, or verify a local backup."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PARTITIONS = tuple(f"{base}_{slot}" for base in
                   ("boot", "vendor_boot", "dtbo", "vbmeta", "vbmeta_system", "vbmeta_vendor")
                   for slot in ("a", "b")) + tuple(
                       "nvram nvdata nvcfg persist protect1 protect2 proinfo".split())
LIMIT = 256 * 1024 * 1024
WARNING = ("WARNING: nvram, nvdata, protect* and proinfo files contain this phone's "
           "IMEI and calibrations. Do not publish or share them; keep copies in two "
           "places. This tool cannot restore them and restoration has not been tested.")


class Adb:
    def __init__(self, program, serial):
        self.command = [program] + (["-s", serial] if serial else [])
        self.mode = None

    def run(self, *args, output=subprocess.PIPE, timeout=300):
        command = " ".join(args)
        prefix = ["su", "-c", command] if self.mode == "android" else ["sudo", "-n", *args]
        return subprocess.run(self.command + ["exec-out"] + prefix, stdout=output,
                              stderr=subprocess.DEVNULL, timeout=timeout)

    def text(self, *args, timeout=300):
        return self.run(*args, timeout=timeout).stdout.decode("ascii", "replace").strip()

    def detect(self):
        # sudo -n first: Ubuntu Touch also has su, which would wait for a password
        for mode in ("ubuntu", "android"):
            self.mode = mode
            try:
                answer = self.text("id", "-u", timeout=30)
            except subprocess.TimeoutExpired:
                continue
            if answer == "0":
                return "/dev/block/by-name/" if mode == "android" else "/dev/disk/by-partlabel/"
        raise ValueError("root access unavailable")


def digest(path):
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(chunk)
    return result.hexdigest()


def remote_digest(adb, path):
    text = adb.text("sha256sum", path)
    match = re.fullmatch(r"([0-9a-fA-F]{64})\s+\*?" + re.escape(path), text)
    if not match:
        raise ValueError("invalid phone SHA-256")
    return match.group(1).lower()


def verify(directory):
    try:
        manifest = json.loads((directory / "manifest.json").read_text(encoding="utf-8"))
        entries = manifest["partitions"]
        if not isinstance(entries, list) or manifest["failures"] or not entries:
            raise ValueError("incomplete backup")
        seen = set()
        for entry in entries:
            name, size, expected = entry["partition"], entry["bytes"], entry["sha256"]
            if (name not in PARTITIONS or name in seen or type(size) is not int or
                    not 0 < size <= LIMIT or not isinstance(expected, str) or
                    not re.fullmatch(r"[0-9a-f]{64}", expected)):
                raise ValueError("invalid manifest entry")
            seen.add(name)
            path = directory / (name + ".img")
            if path.stat().st_size != size or digest(path) != expected:
                raise ValueError("size or SHA-256 mismatch: " + name)
        if seen != set(PARTITIONS):
            raise ValueError("incomplete backup")
        print("Backup verified")
        return 0
    except (OSError, ValueError, KeyError, TypeError):
        print("Backup verification failed")
        return 1


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("outdir", type=Path)
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--serial")
    parser.add_argument("--verify", action="store_true")
    args = parser.parse_args(argv)
    if args.verify:
        return verify(args.outdir)
    print(WARNING)
    try:
        directory = args.outdir.resolve()
        if directory == ROOT or ROOT in directory.parents:
            raise ValueError("output directory must be outside the repository")
        if directory.exists() and (not directory.is_dir() or any(directory.iterdir())):
            raise ValueError("output directory must be empty")
        directory.mkdir(parents=True, exist_ok=True)
        adb = Adb(args.adb, args.serial)
        base = adb.detect()
        entries, failures = [], []
        for name in PARTITIONS:
            try:
                path = base + name
                size_text = adb.text("blockdev", "--getsize64", path)
                if not re.fullmatch(r"[0-9]+", size_text) or not 0 < int(size_text) <= LIMIT:
                    raise ValueError("invalid partition size")
                size = int(size_text)
                before = remote_digest(adb, path)
                part = directory / (name + ".img.part")
                with part.open("wb") as stream:
                    adb.run("cat", path, output=stream)
                if part.stat().st_size != size or digest(part) != before:
                    raise ValueError("size or SHA-256 mismatch")
                if remote_digest(adb, path) != before:
                    raise ValueError("partition changed during backup")
                part.rename(directory / (name + ".img"))
                entries.append({"partition": name, "bytes": size, "sha256": before})
            except (OSError, ValueError, subprocess.SubprocessError) as error:
                reason = str(error) if isinstance(error, ValueError) else "local or ADB error"
                failures.append({"partition": name, "reason": reason})
                print(name + ": " + reason)
        manifest = {"partitions": entries, "failures": failures,
                    "phone_writes": "none", "restore_tested": False}
        (directory / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n",
                                                  encoding="utf-8", newline="\n")
        return 1 if failures else 0
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print("Backup failed: " + (str(error) if isinstance(error, ValueError) else "local or ADB error"))
        return 1
    finally:
        print(WARNING)


if __name__ == "__main__":
    sys.exit(main())
