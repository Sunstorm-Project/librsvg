# librsvg on Solaris 7 SPARC

## Build

Use the AArch64 Linux Sunstorm builder, Python 3.11+, the Debian common-licenses MPL-2.0 file, GCC 15.3 SPARC cross tools and the Rust 1.92.0 bootstrap supplied in the build pipeline under `qualification/rust-solaris7`. Set `SST_RUST_ROOT` to the scratch directory passed to `replay.sh`. Use a private Solaris sysroot. The tested graphics stack includes GLib 2.90.2, Cairo 1.18, GDK Pixbuf 2.44.6, Pango 1.58.3 and libxml2 2.15.4. The library and converter both require the libxml2.so.16 SONAME.

The recipe verifies GNOME's 2.63.4 release archive and fetches Cargo inputs with the original lockfile. Point `SST_RSVG_CARGO_HOME` at a dedicated registry cache. Set `SST_RSVG_OFFLINE=1` to reject network access during a repeat build. The Solaris libc patch comes from the bootstrap. The system-deps patch lets the cfg expression evaluator recognize Solaris while keeping the custom target name for cross pkg-config. Both overrides retain their locked versions. Cargo runs frozen after the paths are substituted.

Build the upstream librsvg-c crate with the C API and Pixbuf features as a static archive. The recipe links that archive into librsvg-2.so.2 with GCC, retaining the previous version globals. This replaces the cargo-cbuild and Meson packaging steps. The installed rsvg-convert is the upstream Rust executable. It contains the Rust renderer directly. The package includes the upstream LGPL text, Rust standard library notices and the Cargo dependency licenses in share/doc/librsvg. The separate GDK Pixbuf loader and introspection data remain disabled.

## CPU scope

The package targets the pipeline's default micro2 flavor, SPARC V8 without FSMULD. LLVM 21 emits STBAR for the Rust target even with cpu=v7. The assembler accepts STBAR for V8 and rejects it for V7. The [V8 manual, B.30](https://download.gaisler.com/technical_notes/external/sparc_manuals/sparcv8.pdf#page=134) assigns the store barrier encoding op3=101000, rs1=15, rd=0. In the [V7 manual, B.26](https://bitsavers.org/pdf/solbourne/101482-00_SPARC_Architecture_Manual_Version_7_Sep88.pdf#page=95) the lower fields are ignored and this encodes a read of Y with the result [discarded, C.10.21](https://bitsavers.org/pdf/solbourne/101482-00_SPARC_Architecture_Manual_Version_7_Sep88.pdf#page=143). That decoding alone does not verify the runtime's memory ordering on V7. The recipe rejects the generic flavor pending separate qualification.

## Upgrade and runtime checks

1. Keep the 2.40.21 package for rollback. Build legacy.c against its headers and library before upgrading. Use the C flags and libraries reported by pkg-config for librsvg-2.0.
2. Run that client on the original release. Check the version, dimensions, Pixbuf channels and Cairo pixels. Save the executable.
3. Install the staged package using pkgadd, run pkgchk on SSTrsvg and inspect both the library and converter with ldd. Run `/bin/ksh recipes/librsvg/test.sh` to check the installed CLI with no loader overrides.
4. Run the saved client again, then run svg and legacy from the build directory's .solaris7 subdirectory. Use an empty environment with PATH=/usr/bin:/opt/sst/bin in a writable directory. The new client checks exact foreground and background colors, visible text, PNG output and rejection of malformed XML.
5. Smoke-test consumers such as XBoard. Check that rollback restores the old client and converter before reapplying the candidate.

## Qualification evidence

The old 2.40.21 SVR4 package passed pkgadd, pkgchk and a simple SVG to PNG conversion on Solaris 7 SPARC in QEMU. In an isolated SS4 QEMU test, the unchanged 2.40.21 client passed against both the old library and a 2.63.4 shared build linked to libxml2.so.16. The new C client passed with 101 changed text pixels and the expected colors. The target XML bindings matched the size, offset and constant probes for both XML header versions. These checks cover the shared library in isolation. Check the installed package and downstream workloads separately.
