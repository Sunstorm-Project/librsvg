PKG_CODE="SSTrsvg"
VERSION="2.63.4"
URL="https://download.gnome.org/sources/librsvg/2.63/librsvg-${VERSION}.tar.xz"
SHA256="31f07d9350dad3f8964fd613c31309ac160fdef13dfac59df6fd082de78d6e8f"

build_librsvg() (
    set -eo pipefail
    # LLVM 21 emits STBAR fences even for the Rust v7 target. The V7
    # decoding discards a Y-register read. Keep the tested V8 baseline.
    if [[ ${FLAVOR_NAME:-} != micro2 || " ${FLAVOR_MCPU:-} " != *" -mcpu=v8 "* ]]; then
        echo "librsvg requires the qualified micro2 (SPARC V8) flavor" >&2
        return 1
    fi
    banner "Building: librsvg ${VERSION}"
    local recipe="$PACKAGES_DIR/librsvg" stage="$STAGING/librsvg"
    local src="$WORK/librsvg-${VERSION}" archive="$SOURCES/librsvg-${VERSION}.tar.xz"
    local b="${SST_RUST_ROOT:?Run qualification/rust-solaris7/replay.sh first}/job"
    local s="$SYSROOT" r="$src/.solaris7"
    ensure_deps librsvg
    download "$URL" "$archive"
    verify_sha256 "$archive" "$SHA256"
    rm -rf "$stage" "$src"
    tar xf "$archive" -C "$WORK"
    mkdir -p "$r"
    export RUSTC_BOOTSTRAP=1 RUSTC="$b/rustc-sysroot.sh"
    export CARGO_HOME="${SST_RSVG_CARGO_HOME:-$SOURCES/librsvg-cargo}" CARGO_TARGET_DIR="$WORK/librsvg-target"
    export PATH="$b/bin:$PATH"
    cargo --version |grep '^cargo 1\.92\.0 '
    "$RUSTC" --version |grep '^rustc 1\.92\.0 '
    cd "$src"
    # Fetch only the checksummed packages selected by the pristine lock.
    # Supply SST_RSVG_OFFLINE=1 for a prepopulated registry cache.
    local fetch=(--locked)
    if [[ ${SST_RSVG_OFFLINE:-0} == 1 ]]; then fetch+=(--offline); fi
    cargo fetch "${fetch[@]}" --target "$b/sparc-sun-solaris7.json" --target aarch64-unknown-linux-gnu
    unset PKG_CONFIG_SYSROOT_DIR PKG_CONFIG_PATH PKG_CONFIG_LIBDIR
    export CARGO_PROFILE_RELEASE_DEBUG=0 CARGO_PROFILE_RELEASE_STRIP=none
    export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_PANIC=abort
    export CARGO_PROFILE_RELEASE_LTO=false CARGO_INCREMENTAL=0 CARGO_BUILD_JOBS=2
    # Solaris stack guards need libsolcompat ahead of libc. Keep the flags
    # in sync with qualification/rust-solaris7/cargo.sh in the pipeline.
    export RUSTFLAGS="--cfg sunstorm_solaris7 --check-cfg=cfg(sunstorm_solaris7) \
-Zpre-link-arg=-Wl,--no-as-needed -Zpre-link-arg=-lsolcompat -Zpre-link-arg=-Wl,--as-needed \
-Clink-arg=--sysroot=$s -Clink-arg=-mcpu=v7 -Clink-arg=-mno-fsmuld -Clink-arg=-Wl,--disable-new-dtags,-rpath,/opt/sst/lib \
-Clink-arg=$b/sol7.o -Clink-arg=-Wl,--wrap=strerror_r -Clink-arg=-lsolcompat -Clink-arg=-lpthread -Clink-arg=-lrt -Clink-arg=-lnsl -Clink-arg=-lsocket"
    export CC_sparc_sun_solaris7=sparc-sun-solaris2.7-gcc AR_sparc_sun_solaris7=sparc-sun-solaris2.7-ar
    export CFLAGS_sparc_sun_solaris7="--sysroot=$s -mcpu=v7 -mno-fsmuld -D__EXTENSIONS__ -D_POSIX_PTHREAD_SEMANTICS -I$s/opt/sst/include"
    export PKG_CONFIG_SYSROOT_DIR_sparc_sun_solaris7="$s" PKG_CONFIG_LIBDIR_sparc_sun_solaris7="$s/opt/sst/lib/pkgconfig:$s/usr/lib/pkgconfig"
    export PKG_CONFIG_ALLOW_CROSS_sparc_sun_solaris7=1
    local tarball
    if [ ! -d "$r/system-deps-9.0.1" ]; then
      tarball=$(echo "$CARGO_HOME"/registry/cache/*/system-deps-9.0.1.crate)
      echo "db551ad38aac61d5e0343e0eeeb0163be3115c4e23b6a025959570ee0c03c67d  $tarball"|sha256sum -c -
      tar xf "$tarball" -C "$r"
      # target-lexicon recognizes sparc-sun-solaris. Only normalize the triplet
      # for the cfg evaluator. Keep pkg-config keyed to the actual target.
      sed -i 's/= target.parse().unwrap_or_else/= (if target == "sparc-sun-solaris7" { "sparc-sun-solaris" } else { target.as_str() }).parse().unwrap_or_else/' "$r/system-deps-9.0.1/src/lib.rs"
    fi
    local cfg=(--config "patch.crates-io.system-deps.path=\"$r/system-deps-9.0.1\"" --config "patch.crates-io.libc.path=\"$b/libc-rsvg-sol7\"")
    # Both source overrides retain every version and dependency in the
    # upstream graph. Only the registry metadata becomes inapplicable.
    cp Cargo.lock "$r/upstream.lock"
    python3 - <<'PY'
from pathlib import Path
import tomllib
path = Path("Cargo.lock")
blocks = path.read_text().split("[[package]]")
overrides = {
    ("libc", "0.2.191"): "65cd87c9a6d60536580b316ad985726104730a5151c99845f2490428ef91240a",
    ("system-deps", "9.0.1"): "db551ad38aac61d5e0343e0eeeb0163be3115c4e23b6a025959570ee0c03c67d",
}
for i, block in enumerate(blocks[1:], 1):
    package = tomllib.loads(block)
    key = package["name"], package["version"]
    if key in overrides:
        if package["checksum"] != overrides.pop(key):
            raise SystemExit(f"Unexpected checksum for {key}")
        blocks[i] = "".join(line for line in block.splitlines(True)
                            if not line.startswith(("source =", "checksum =")))
if overrides:
    raise SystemExit(f"Missing packages {overrides}")
path.write_text("[[package]]".join(blocks))
PY
    local target=(--frozen --release --target "$b/sparc-sun-solaris7.json")
    cargo "${cfg[@]}" rustc "${target[@]}" -p librsvg-c --features capi,pixbuf --lib --crate-type staticlib
    cargo "${cfg[@]}" build "${target[@]}" -p rsvg_convert
    cargo "${cfg[@]}" tree --frozen --target "$b/sparc-sun-solaris7.json" \
        -p librsvg-c -p rsvg_convert --features capi,pixbuf --edges normal,build \
        --prefix none --format '{p}' > "$r/crates"
    local doc="$stage$PREFIX/share/doc/librsvg"
    # Include upstream LGPL text, Rust runtime notices and crate licenses.
    mkdir -p "$doc"
    cp COPYING.LIB "$doc"
    python3 "$recipe/notices.py" "$r" "$doc" "$b"
    source "$recipe/stage.sh"
)
