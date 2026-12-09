"""Validate the opkg repositories produced by LEDE before publishing them."""

import gzip
import hashlib
import re
import subprocess
import sys
from email.parser import BytesHeaderParser
from pathlib import Path


def check_repository(repo, signed):
    with gzip.open(repo / "Packages.gz", "rb") as index:
        contents = index.read()
    if signed:
        if contents != (repo / "Packages").read_bytes():
            raise ValueError(f"{repo}/Packages.gz differs from the signed index")
        subprocess.run(
            ["staging_dir/host/bin/usign", "-V", "-p", "key-build.pub",
             "-m", repo / "Packages", "-x", repo / "Packages.sig"],
            check=True,
        )

    names = set()
    parser = BytesHeaderParser()
    for stanza in contents.strip().split(b"\n\n"):
        if not stanza.strip():
            continue  # LEDE creates indexes even for empty feeds.
        fields = parser.parsebytes(stanza.strip())
        name = fields.get("Package")
        filename = fields.get("Filename", "")
        if not name or not filename.endswith(".ipk") or Path(filename).name != filename:
            raise ValueError(f"{repo}: invalid index entry for {name!r}: {filename!r}")
        ipk = repo / filename
        size = ipk.stat().st_size
        if not size or str(size) != fields.get("Size"):
            raise ValueError(f"{ipk}: size differs from index or file is empty")
        with ipk.open("rb") as payload:
            if hashlib.file_digest(payload, "sha256").hexdigest() != fields.get("SHA256sum"):
                raise ValueError(f"{ipk}: SHA-256 differs from index")

        if name == "luci-app-passwall2":
            depends = {dep.strip().split(" ", 1)[0] for dep in fields.get("Depends", "").split(",")}
            if not {"xray-core", "sing-box"} <= depends:
                raise ValueError(f"{ipk}: PassWall2 must depend on xray-core and sing-box")
        # LEDE appends ABIVersion to the binary name of versioned libraries.
        names.add(name.removesuffix(fields.get("ABIVersion", "")))
    return names


def main(target):
    config = Path(".config").read_text()
    arch = re.search(r'^CONFIG_TARGET_ARCH_PACKAGES="([^"]+)"$', config, re.M)
    if not arch:
        raise ValueError("Missing CONFIG_TARGET_ARCH_PACKAGES in the resolved .config")
    signed = "CONFIG_SIGNED_PACKAGES=y" in config.splitlines()
    arch_root = Path("bin/packages") / arch[1]
    target_repo = target / "packages"
    repos = {target_repo: check_repository(target_repo, signed)}
    for repo in sorted(arch_root.iterdir()):
        if repo.is_dir():
            repos[repo] = check_repository(repo, signed)
    if not repos[target_repo] or not any(names for repo, names in repos.items() if repo != target_repo):
        raise ValueError("Missing indexed IPKs in the target or architecture repositories")

    # Use LEDE's package metadata to distinguish real modules from Kconfig choices
    # and locate each IPK in the same repository used by FeedPackageDir.
    selected = set(re.findall(r"^CONFIG_PACKAGE_([^=\s]+)=m$", config, re.M))
    expected = {}
    package = None
    with Path("tmp/.packageinfo").open(errors="replace") as metadata:
        for line in metadata:
            if line.startswith("Package: "):
                package = line.removeprefix("Package: ").strip()
                if package in selected:
                    expected[package] = target_repo
            elif line.startswith("Repository: ") and package in selected:
                expected[package] = arch_root / line.removeprefix("Repository: ").strip()
    missing = [f"{name} ({repo})" for name, repo in expected.items()
               if name not in repos.get(repo, set())]
    if missing:
        raise ValueError("Missing indexed module IPKs: " + ", ".join(sorted(missing)))
    print(f"Verified {len(repos)} repositories and {len(expected)} selected module packages")


if __name__ == "__main__":
    try:
        main(Path(sys.argv[1]))
    except (OSError, ValueError, EOFError, subprocess.CalledProcessError) as error:
        sys.exit(f"IPK repository check failed: {error}")
