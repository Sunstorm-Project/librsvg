"""Collect notices for the Cargo graph, including build dependencies."""
from hashlib import sha256
from pathlib import Path
import os
import re
import sys
import tarfile
import tomllib

work, docs, sdk = map(Path, sys.argv[1:])
registry = Path(os.environ["CARGO_HOME"]) / "registry" / "cache"
upstream = tomllib.loads((work / "upstream.lock").read_text())
packages = {(p["name"], p["version"]): p for p in upstream["package"]}
graph = set(re.findall(r"^([\w-]+) v(\S+)", (work / "crates").read_text(), re.M))
if ("librsvg-c", "2.63.4") not in graph or ("rsvg_convert", "2.63.4") not in graph:
    raise SystemExit("Missing librsvg components in Cargo graph")


def verify(path, digest):
    if sha256(path.read_bytes()).hexdigest() != digest:
        raise SystemExit(f"Digest mismatch for {path}")


def archive_text(archive, name):
    return archive.extractfile(name).read().decode("utf-8")


rust = sdk / "rustc.tar.xz"
verify(rust, "7c8706fad4c038b5eacab0092e15db54d2b365d5f3323ca046fe987f814e7826")
with tarfile.open(rust, mode="r|xz") as archive:
    for member in archive:
        if member.name.endswith("/rustc/share/doc/rust/COPYRIGHT-library.html"):
            (docs / "COPYRIGHT-library.html").write_bytes(archive.extractfile(member).read())
            break
    else:
        raise SystemExit("Missing Rust standard library notices")

with (docs / "THIRD-PARTY.txt").open("w", encoding="utf-8") as output:
    print("Cargo dependencies for librsvg and rsvg-convert, including build tools.", file=output)
    for name, version in sorted(graph):
        package = packages[name, version]
        if name in {"librsvg", "librsvg-c", "rsvg_convert"}:
            continue
        root = f"{name}-{version}"
        path, = registry.glob(f"*/{root}.crate")
        verify(path, package["checksum"])
        with tarfile.open(path, mode="r:gz") as archive:
            metadata = tomllib.loads(archive_text(archive, f"{root}/Cargo.toml"))["package"]
            print(f"\n{root}\nhttps://crates.io/crates/{name}/{version}", file=output)
            print(metadata.get("license", metadata.get("license-file", "")), file=output)
            files = sorted(m.name for m in archive if m.isfile() and
                           re.fullmatch(r"[^/]+/(copyright|licen[sc]e|notice|copying)[^/]*", m.name, re.I))
            if files:
                for filename in files:
                    print(filename, archive_text(archive, filename), sep="\n", file=output)
            elif root == "selectors-0.40.0":
                mpl = Path("/usr/share/common-licenses/MPL-2.0")
                verify(mpl, "fab3dd6bdab226f1c08630b1dd917e11fcb4ec5e1e020e2c16f83a0a13863e85")
                print(mpl.read_text(), file=output)
            elif root == "mutants-0.0.4":
                # The proc-macro crate carries its copyright in the source.
                copyright_line = archive_text(archive, f"{root}/src/lib.rs").splitlines()[0]
                print(copyright_line.removeprefix("// "), file=output)
                print(mit_terms, file=output)
            else:
                raise SystemExit(f"Review missing license text in {root}")
            if root == "libc-0.2.191":
                mit_terms = archive_text(archive, f"{root}/LICENSE-MIT").split("\n\n", 1)[1]
