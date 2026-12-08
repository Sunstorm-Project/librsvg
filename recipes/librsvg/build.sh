PKG_CODE="SSTrsvg"
# librsvg is pinned at 2.40.21 — the last pure-C release before the
# project migrated to a Rust-based build system in 2.41. On SPARC
# Solaris 7 this is "latest stable": rustc has no sparc-sun-solaris2.7
# target, and even rustc's tier-3 sparc-unknown-linux-gnu target
# doesn't carry Solaris syscall compatibility in std. librsvg
# 2.41+ cannot be cross-compiled to this platform until Rust gains
# a SPARC Solaris target, which is not on any roadmap.
#
# This is a hard platform constraint, not a choice to defer an
# upgrade. When evaluating "latest stable" per-package, read it as
# "latest stable that can actually target SPARC Solaris 7".
VERSION="2.40.21"
URL="https://download.gnome.org/sources/librsvg/2.40/librsvg-${VERSION}.tar.xz"
SHA256="f7628905f1cada84e87e2b14883ed57d8094dca3281d5bcb24ece4279e9a92ba"

build_librsvg() {
    banner "Building: librsvg ${VERSION} (last pure-C release before Rust migration)"
    local staging_destination="${STAGING}/librsvg"
    local source_directory="${WORK}/librsvg-${VERSION}"
    rm -rf "$staging_destination" "${source_directory}"

    ensure_deps librsvg

    download "${URL}" "${SOURCES}/librsvg-${VERSION}.tar.xz"
    verify_sha256 "${SOURCES}/librsvg-${VERSION}.tar.xz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/librsvg-${VERSION}.tar.xz"

    # librsvg's Makefile.am shells out to glib-mkenums (Python script
    # installed by SSTglib under ${SYSROOT}${PREFIX}/bin). Autotools
    # doesn't walk that dir by default; prepend for this build only so
    # the generator invocations resolve.
    PATH="${SYSROOT}${PREFIX}/bin:${PATH}" \
    std_cross_build librsvg "${source_directory}" "$staging_destination" \
        --disable-static \
        --disable-introspection \
        --disable-gtk-doc \
        --disable-pixbuf-loader \
        --disable-Bsymbolic

    # Stage for downstream (xboard needs librsvg)
    cp -rP "${staging_destination}${PREFIX}/lib"/librsvg-2.so* "${SYSROOT}${PREFIX}/lib/" 2>/dev/null || true
    cp -r  "${staging_destination}${PREFIX}/include"/* "${SYSROOT}${PREFIX}/include/" 2>/dev/null || true
    mkdir -p "${SYSROOT}${PREFIX}/lib/pkgconfig"
    cp "${staging_destination}${PREFIX}/lib/pkgconfig"/librsvg-2.0.pc \
        "${SYSROOT}${PREFIX}/lib/pkgconfig/" 2>/dev/null || true

    pkg_staging "${PKG_CODE}" "${VERSION}" "${staging_destination}" "${PACKAGES_DIR}/librsvg"
}
