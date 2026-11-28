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
    "tools/check_publication.py", ".github/workflows/publication.yml",
}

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
        if size > 128 * 1024:
            errors.append(f"Oversized public file: {path}")
            continue
        raw = git("cat-file", "blob", oid)
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError:
            errors.append(f"Non-UTF-8 file: {path}")
            continue
        if b"\0" in raw:
            errors.append(f"Binary content: {path}")
        for label, pattern in PATTERNS.items():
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
