#!/usr/bin/env python3
import re
import shutil
import tarfile
import urllib.request
from io import BytesIO
from pathlib import Path

DEST_ROOT = Path("./src-tauri/packages")
IMPORT_RE = re.compile(r'@preview/([a-zA-Z0-9_-]+):([0-9]+\.[0-9]+\.[0-9]+)')

def gather_packages_from_template() -> set[tuple[str, str]]:
    packages: set[tuple[str, str]] = set()
    for template in Path("src-tauri/templates").glob("*.typ"):
        content = template.read_text(encoding="utf-8", errors="ignore")
        packages.update(IMPORT_RE.findall(content))
    return packages


def download_and_resolve(name: str, version: str, visited: set[tuple[str, str]]) -> None:
    if (name, version) in visited:
        return
    visited.add((name, version))

    dest_dir = DEST_ROOT / "preview" / name / version

    if not dest_dir.exists():
        url = f"https://packages.typst.org/preview/{name}-{version}.tar.gz"
        print(f"Downloading @preview/{name}:{version}...")
        dest_dir.mkdir(parents=True, exist_ok=True)
        with urllib.request.urlopen(url) as resp:
            data = resp.read()
        with tarfile.open(fileobj=BytesIO(data), mode="r:gz") as tar:
            tar.extractall(path=dest_dir, filter="data")
    else:
        print(f"Already cached @preview/{name}:{version}")

    # Scan all extracted .typ files for transitive @preview imports
    discovered: set[tuple[str, str]] = set()
    for typ_file in dest_dir.rglob("*.typ"):
        content = typ_file.read_text(encoding="utf-8", errors="ignore")
        for dep_name, dep_version in IMPORT_RE.findall(content):
            discovered.add((dep_name, dep_version))

    for dep_name, dep_version in sorted(discovered):
        download_and_resolve(dep_name, dep_version, visited)


def remove_unused_packages(used_packages: set[tuple[str, str]]) -> None:
    preview_dir = DEST_ROOT / "preview"
    if not preview_dir.exists():
        return

    for package_dir in preview_dir.iterdir():
        if not package_dir.is_dir():
            continue
        for version_dir in package_dir.iterdir():
            if version_dir.is_dir() and (package_dir.name, version_dir.name) not in used_packages:
                print(f"Removing unused @preview/{package_dir.name}:{version_dir.name}")
                shutil.rmtree(version_dir)
        if not any(package_dir.iterdir()):
            package_dir.rmdir()


if __name__ == "__main__":
    seen: set[tuple[str, str]] = set()
    packages = gather_packages_from_template()
    for pkg_name, pkg_ver in sorted(packages):
        download_and_resolve(pkg_name, pkg_ver, seen)
    remove_unused_packages(seen)
    print(f"Done! {len(seen)} total package(s) ready in ./{DEST_ROOT}")
