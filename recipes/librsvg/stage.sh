# Sourced in build_librsvg's subshell. The upstream Rust converter links
# the rendering crate directly. C clients use the shared library below.
export PKG_CONFIG_SYSROOT_DIR="$SYSROOT" PKG_CONFIG_LIBDIR="$PKG_CONFIG_LIBDIR_sparc_sun_solaris7"
local output="$stage$PREFIX" release="$CARGO_TARGET_DIR/sparc-sun-solaris7/release"
local inc="$output/include/librsvg-2.0" lib="$output/lib"
local headers="$inc/librsvg"
local deps="gdk-pixbuf-2.0 gio-2.0 gmodule-2.0 cairo-gobject cairo-png cairo-ft fontconfig freetype2 harfbuzz libxml-2.0 pangocairo pangoft2"
local libs flags
libs=$(pkg-config --libs $deps)
flags=$(pkg-config --cflags $deps)
mkdir -p "$output/bin" "$headers" "$lib/pkgconfig"
install -m 755 "$release/rsvg-convert" "$output/bin"
cp include/librsvg/{rsvg,rsvg-pixbuf,rsvg-cairo}.h "$headers"
sed 's/@LIBRSVG_HAVE_PIXBUF@/1/g' include/librsvg/rsvg-features.h.in > "$headers/rsvg-features.h"
sed 's/@LIBRSVG_MAJOR_VERSION@/2/g;s/@LIBRSVG_MINOR_VERSION@/63/g;s/@LIBRSVG_MICRO_VERSION@/4/g;s/@PACKAGE_VERSION@/2.63.4/g' \
    include/librsvg/rsvg-version.h.in > "$headers/rsvg-version.h"

# Preserve the 2.40 header names and global variables for existing clients.
echo '#include <librsvg/rsvg.h>' > "$headers/librsvg-enum-types.h"
cat > "$headers/librsvg-features.h" <<'HEADER'
#ifndef SST_LIBRSVG_FEATURES_H
#define SST_LIBRSVG_FEATURES_H
#include <librsvg/rsvg.h>
G_BEGIN_DECLS
extern const guint librsvg_major_version;
extern const guint librsvg_minor_version;
extern const guint librsvg_micro_version;
extern const char librsvg_version[];
G_END_DECLS
#endif
HEADER
echo '#include <librsvg/librsvg-features.h>' >> "$headers/rsvg.h"
cat > "$lib/pkgconfig/librsvg-2.0.pc" <<'PC'
prefix=/opt/sst
libdir=${prefix}/lib
includedir=${prefix}/include
svgz_supported=true
css_supported=true

Name: librsvg
Description: SVG rendering library
Version: 2.63.4
Requires: glib-2.0 gio-2.0 gdk-pixbuf-2.0 cairo
Libs: -L${libdir} -lrsvg-2 -lm
Cflags: -I${includedir}/librsvg-2.0
PC

"$CC" $COMMON_CFLAGS $COMMON_CPPFLAGS -I"$inc" $flags -fPIC \
    -c "$recipe/rsvg-legacy-version.c" -o "$r/version.o"
"$CC" $COMMON_CFLAGS $COMMON_CPPFLAGS -fPIC -D_REENTRANT -c "$b/sol7.c" -o "$r/sol7.o"
"$CC" $COMMON_CFLAGS $COMMON_LDFLAGS -shared \
    -Wl,-soname,librsvg-2.so.2,--gc-sections,--wrap=strerror_r,--version-script="$recipe/rsvg.map",-z,defs \
    -o "$lib/librsvg-2.so.$VERSION" "$r/version.o" "$r/sol7.o" \
    -Wl,--whole-archive "$release/liblibrsvg_c.a" -Wl,--no-whole-archive \
    $COMMON_LIBS $libs -lpthread -lrt -lm -lgcc_s
ln -s "librsvg-2.so.$VERSION" "$lib/librsvg-2.so.2"
ln -s librsvg-2.so.2 "$lib/librsvg-2.so"

for elf in "$lib/librsvg-2.so.2" "$output/bin/rsvg-convert"; do
    readelf -d "$elf" > "$r/dynamic"
    grep -F '[libxml2.so.16]' "$r/dynamic"
    grep -F '[/opt/sst/lib]' "$r/dynamic"
    [[ $(awk '/NEEDED/ {print $NF; exit}' "$r/dynamic") == '[libsolcompat.so.1]' ]]
    if grep -E 'TEXTREL|libxml2\.so\.2\]' "$r/dynamic"; then return 1; fi
done

# Compare the complete C export set, including all legacy public symbols.
nm -D --defined-only "$lib/librsvg-2.so.2" | awk '{print $3}' | LC_ALL=C sort -u > "$r/exports"
diff -u "$recipe/exports-2.63.4" "$r/exports"

# Compile probes but keep them out of the distribution.
for client in svg legacy; do
    "$CC" $COMMON_CFLAGS -I"$inc" $COMMON_CPPFLAGS $flags "$recipe/$client.c" \
        $COMMON_LDFLAGS "$lib/librsvg-2.so.2" $COMMON_LIBS $libs -lpthread -lrt -lm -o "$r/$client"
done
cp -a "$lib"/librsvg-2.so* "$SYSROOT$PREFIX/lib/"
cp -a "$inc" "$SYSROOT$PREFIX/include/"
cp "$lib/pkgconfig/librsvg-2.0.pc" "$SYSROOT$PREFIX/lib/pkgconfig/"
pkg_staging "$PKG_CODE" "$VERSION" "$stage" "$recipe"
