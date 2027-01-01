"""Verify LEDE's APK feeds against the firmware and archive the verified files."""

import json
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

APK = "staging_dir/host/bin/apk"
ARCH = "arm_cortex-a7_neon-vfpv4"
ARCH_ROOT = Path("bin/packages") / ARCH


def selected_modules(config, target_repo):
    # Ignore Kconfig choices that do not describe packages. Match FeedPackageDir.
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
                expected[package] = ARCH_ROOT / line.removeprefix("Repository: ").strip()
    if not {"luci-app-passwall2", "sing-box", "xray-core"} <= expected.keys():
        raise ValueError("Missing PassWall2 or its core modules in the build metadata")
    return expected


def verify_feed(repo, dest, apk):
    index = repo / "packages.adb"
    subprocess.run([*apk, "verify", index], check=True)
    entries = json.loads(subprocess.check_output(
        [*apk, "adbdump", "--format", "json", index]
    ))["packages"]

    names = set()
    files = set()
    for entry in entries:
        name = entry["name"]
        filename = f"{name}-{entry['version']}.apk"
        if Path(filename).name != filename or filename in files:
            raise ValueError(f"{index}: invalid or duplicate entry {filename}")
        if entry["arch"] not in (ARCH, "noarch"):
            raise ValueError(f"{index}: wrong architecture for {name}")
        if not entry["file-size"] or (repo / filename).stat().st_size != entry["file-size"]:
            raise ValueError(f"{repo / filename}: size differs from signed index")
        if name == "luci-app-passwall2":
            deps = {re.split(r"[<>=~]", dep, 1)[0] for dep in entry.get("depends", [])}
            if not {"xray-core", "sing-box"} <= deps:
                raise ValueError(f"{index}: PassWall2 must depend on xray-core and sing-box")
        names.add(name)
        # Versioned libraries provide their unsuffixed Kconfig package name.
        names.update(p for p in entry.get("provides", [])
                     if p.startswith("lib") and name.startswith(p))
        files.add(filename)

    if not files or files != {path.name for path in repo.glob("*.apk")}:
        raise ValueError(f"{repo}: empty index or APK files differ from signed index")

    # LEDE signs the index. Fetching to an empty directory checks each package's
    # identity and contents against that index, including unsigned local APKs.
    dest.mkdir(parents=True)
    subprocess.run([*apk, "--repository", index.resolve(), "fetch", "--quiet",
                    "--output", dest, "*"], check=True)
    if files != {path.name for path in dest.iterdir()}:
        raise ValueError(f"{repo}: apk fetch did not verify every indexed package")
    shutil.copyfile(index, dest / index.name)
    return names


def main(target, root):
    config = Path(".config").read_text()
    if f'CONFIG_TARGET_ARCH_PACKAGES="{ARCH}"' not in config.splitlines():
        raise ValueError("Unexpected RT-ACRH17 package architecture")
    expected = selected_modules(config, target / "packages")
    key = root / "etc/apk/keys/public-key.pem"
    if key.read_bytes() != Path("public-key.pem").read_bytes():
        raise ValueError("Firmware does not contain this build's APK public key")

    with tempfile.TemporaryDirectory(dir=Path.cwd()) as temp:
        work = Path(temp)
        keys = work / "keys"
        keys.mkdir()
        shutil.copyfile(key, keys / key.name)
        apk = [APK, "--arch", ARCH, "--no-network", "--no-cache", "--keys-dir", keys,
               "--repositories-file", "/dev/null"]
        archive = work / "archive"
        repos = {}
        indexes = []
        for repo in [target / "packages", *sorted(ARCH_ROOT.iterdir())]:
            if not repo.is_dir():
                continue
            if not (repo / "packages.adb").exists() and not any(repo.glob("*.apk")):
                continue  # LEDE skips empty feeds when creating indexes.
            dest = archive / repo.relative_to("bin")
            repos[repo] = verify_feed(repo, dest, [*apk, "--root", work])
            indexes.append(dest / "packages.adb")

        if (target / "packages") not in repos or len(repos) < 2:
            raise ValueError("Missing target or architecture APK repositories")
        missing = [f"{name} ({repo})" for name, repo in expected.items()
                   if name not in repos.get(repo, set())]
        if missing:
            raise ValueError("Missing indexed modules: " + ", ".join(sorted(missing)))

        # Resolve dependencies using only the staged repositories and this image.
        sources = [arg for index in indexes for arg in ("--repository", index)]
        subprocess.run([*apk, "--root", root.resolve(), *sources, "add", "--simulate",
                        "luci-app-passwall2"], check=True)
        (archive / "repositories.txt").write_text(
            "".join(f"{index.relative_to(archive)}\n" for index in indexes)
        )
        with tarfile.open(work / "apks.tar.gz", "w:gz", compresslevel=1) as output:
            for item in sorted(archive.iterdir()):
                output.add(item, arcname=item.name)
        (work / "apks.tar.gz").replace("apks.tar.gz")
    print(f"Verified {len(repos)} signed repositories and {len(expected)} module packages")


if __name__ == "__main__":
    try:
        main(Path(sys.argv[1]), Path(sys.argv[2]))
    except (OSError, KeyError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"APK repository check failed: {error}")
