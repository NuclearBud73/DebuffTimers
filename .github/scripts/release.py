"""Build the installable addon and publish newer versions from main."""
import os
import re
import subprocess
import zipfile
from pathlib import Path


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True).strip()


def version_key(tag):
    if not re.fullmatch(r"v(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){2}", tag):
        raise SystemExit(f"Expected vX.Y.Z, got {tag!r}")
    return tuple(map(int, tag[1:].split(".")))


def package():
    root = Path("DebuffTimers")
    toc = root / "DebuffTimers.toc"
    lines = toc.read_text(encoding="utf-8-sig").splitlines()
    versions = [s.split(":", 1)[1].strip() for s in lines if s.startswith("## Version:")]
    if len(versions) != 1:
        raise SystemExit("Expected one ## Version: X.Y.Z in DebuffTimers.toc")
    version = versions[0]
    version_key('v' + version)
    archive = f"DebuffTimers-{version}.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as z:
        for path in sorted(root.rglob("*")):
            if path.is_symlink():
                raise SystemExit(f"Unexpected symbolic link: {path}")
            if path.is_file():
                z.write(path, path.as_posix())
    with zipfile.ZipFile(archive) as z:
        required = {toc.as_posix(), "DebuffTimers/DebuffTimers.lua"}
        for line in lines:
            name = line.strip().replace(chr(92), "/")
            if name and not name.startswith("#"):
                required.add((root / name).as_posix())
        missing = required.difference(z.namelist())
        if missing or z.testzip() is not None:
            raise SystemExit(f"Invalid ZIP or missing addon files: {missing}")
        print(archive, *z.namelist(), sep="\n")
    return "v" + version, archive


def main():
    tag, archive = package()
    repo = "repos/" + os.environ["GITHUB_REPOSITORY"]
    sha = os.environ["GITHUB_SHA"]
    latest = gh("api", repo + "/releases/latest", "--jq", ".tag_name")
    if version_key(tag) <= version_key(latest):
        print(f"Skipping {tag} because the latest release is {latest}.")
        return

    target = gh("api", repo + "/git/matching-refs/tags/" + tag, "--jq",
                f'.[] | select(.ref == "refs/tags/{tag}") | .object.sha')
    if target and target != sha:
        raise SystemExit(f"{tag} already points to another commit.")
    print(gh("release", "create", tag, archive, "--target", sha,
             "--title", f"DebuffTimers {tag[1:]}", "--generate-notes",
             "--notes", f"Download {archive} below and extract the DebuffTimers folder into Interface/AddOns."))


if __name__ == "__main__":
    main()
