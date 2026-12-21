#!/usr/bin/env python3
"""Build, verify, or draft a binary-only Ripcord release. Never publish."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
DMG = ROOT / "dist/Ripcord.dmg"
REPO = "falling-duke/ripcord"
VERSION = re.compile(r"(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def run(step, *command, stdin=None):
    # Apple tools print signing identities and request IDs even on successful runs.
    result = subprocess.run(command, cwd=ROOT, input=stdin, stdout=subprocess.PIPE,
                            stderr=subprocess.DEVNULL, text=True, errors="replace")
    require(result.returncode == 0, f"{step} failed. Stopping here.")
    return result.stdout


def version(value):
    match = VERSION.fullmatch(value)
    require(match, "Expected a stable three-part version, such as 0.1.2.")
    return tuple(map(int, match.groups()))


def app_info(path):
    info = plistlib.loads(path.read_bytes())
    number, build = info["CFBundleShortVersionString"], info["CFBundleVersion"]
    version(number)
    require(re.fullmatch("[1-9][0-9]*", build), "Build must be a positive integer.")
    return number, int(build), info["CFBundleIdentifier"]


def signer(path):
    run("Signature verification", "codesign", "--verify", "--deep", "--strict",
        "--all-architectures", path)
    # codesign writes its display output to stderr. Inspect only in memory.
    result = subprocess.run(["codesign", "-dvv", path], capture_output=True, text=True)
    team = re.search(r"^TeamIdentifier=([A-Z0-9]{10})$", result.stderr, re.M)
    require(result.returncode == 0 and team and "Authority=Developer ID Application:" in result.stderr,
            "Expected a Developer ID Application signature.")
    return team[1]


def verify(expected):
    require(DMG.is_file() and not DMG.is_symlink(), "Missing dist/Ripcord.dmg.")
    digest = hashlib.sha256(DMG.read_bytes()).hexdigest()
    run("Image integrity", "hdiutil", "verify", DMG)
    team = signer(DMG)
    run("Stapled notarization ticket", "xcrun", "stapler", "validate", DMG)
    run("Gatekeeper image assessment", "spctl", "--assess", "--type", "open",
        "--context", "context:primary-signature", DMG)
    with tempfile.TemporaryDirectory() as mount:
        run("Read-only mount", "hdiutil", "attach", "-quiet", "-nobrowse", "-readonly",
            "-noautoopen", "-mountpoint", mount, DMG)
        try:
            app = Path(mount) / "Ripcord.app"
            require(not app.is_symlink() and signer(app) == team, "Unexpected app signature.")
            require(app_info(app / "Contents/Info.plist") == expected, "Wrong app version or bundle.")
            run("Universal binary check", "lipo", app / "Contents/MacOS/Ripcord",
                "-verify_arch", "arm64", "x86_64")
            run("Gatekeeper app assessment", "spctl", "--assess", "--type", "execute", app)
        finally:
            run("Unmount", "hdiutil", "detach", "-quiet", mount)
    print("Verified the app, disk image and stapled ticket.")
    return digest


def ensure_newer(number, build, releases):
    for release in releases:
        tag = release["tag_name"].removeprefix("v")
        require(tag != number, "That version already has a draft or release.")
        if release["draft"] or release["prerelease"]:
            continue
        require(version(number) > version(tag), "Increase the release version.")
        last = re.search(r"^Mac build ([0-9]+)\b", release.get("body") or "", re.M)
        require(not last or build > int(last[1]), "Increase the build number.")


def check_history(number, build):
    pages = run("Release lookup", "gh", "api", "--hostname", "github.com", "--paginate",
                "--slurp", f"repos/{REPO}/releases?per_page=100")
    ensure_newer(number, build, (item for page in json.loads(pages) for item in page))


def draft(number, build, digest, notes):
    tag = f"v{number}"
    body = (f"{notes.strip()}\n\nMac build {build} · [Terms of use](https://ripcordlabs.app/terms) · [Privacy](https://ripcordlabs.app/privacy)"
            f"\n\nSHA-256 for `Ripcord.dmg`\n\n`{digest}`\n")
    repo = f"github.com/{REPO}"
    check_history(number, build)
    require(hashlib.sha256(DMG.read_bytes()).hexdigest() == digest, "Installer changed after validation.")
    run("Draft creation", "gh", "release", "create", tag, "--repo", repo, "--draft",
        "--target", "main", "--title", f"Ripcord {number} for Mac", "--notes-file", "-", DMG, stdin=body)
    print("Draft created. Verifying the uploaded installer.")
    release = json.loads(run("Draft lookup", "gh", "release", "view", tag, "--repo", repo,
                             "--json", "tagName,targetCommitish,isDraft,isPrerelease,body,assets"))
    require(release["isDraft"] and not release["isPrerelease"] and release["tagName"] == tag
            and release["targetCommitish"] == "main" and digest in release["body"]
            and [asset["name"] for asset in release["assets"]] == [DMG.name],
            "Unexpected draft contents. Review the draft before publishing.")
    with tempfile.TemporaryDirectory() as folder:
        copy = Path(folder) / DMG.name
        run("Draft download", "gh", "release", "download", tag, "--repo", repo,
            "--pattern", DMG.name, "--output", copy)
        require(hashlib.sha256(copy.read_bytes()).hexdigest() == digest,
                "Draft download checksum mismatch. Keep it unpublished.")
    print("Verified one matching installer in the draft. Nothing was published.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="mode", required=True)
    commands.add_parser("build", help="Test, sign, notarize and verify")
    commands.add_parser("verify", help="Check the existing disk image without rebuilding")
    upload = commands.add_parser("draft", help="Verify and upload only the DMG to a GitHub draft")
    upload.add_argument("--notes-file", type=Path, required=True)
    args = parser.parse_args()
    info = app_info(ROOT / "Info.plist")
    number, build, _ = info
    if args.mode == "build":
        require(os.getenv("NOTARY_PROFILE"), "Set NOTARY_PROFILE to your saved Keychain profile.")
        check_history(number, build)
        print("Running tests, then building and submitting to Apple for notarization.", flush=True)
        run("Swift tests", "swift", "test")
        run("Build and notarization", "./build.sh", "dmg")
    digest = verify(info)
    if args.mode == "draft":
        notes = args.notes_file.read_text(encoding="utf-8")
        require(notes.strip(), "Write release notes before creating a draft.")
        draft(number, build, digest, notes)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, plistlib.InvalidFileException):
        sys.exit("Could not read a required file, command or response. Check the release setup.")
