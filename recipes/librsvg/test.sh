#!/usr/xpg4/bin/sh
# Run after package installation on Solaris 7 SPARC.
set -eu
LD_LIBRARY_PATH=
LD_PRELOAD=
unset LD_LIBRARY_PATH LD_PRELOAD
prefix=${SST_PREFIX:-/opt/sst}
converter="$prefix/bin/rsvg-convert"
for file in "$converter" "$prefix/lib/librsvg-2.so.2.63.4"; do
    test -f "$file"
    ldd "$file" | /usr/xpg4/bin/grep '/opt/sst/lib/libxml2\.so\.16' >/dev/null
done
test -f "$prefix/lib/librsvg-2.so.2"
test -f "$prefix/lib/librsvg-2.so"
test -f "$prefix/include/librsvg-2.0/librsvg/rsvg.h"
"$converter" --version | /usr/xpg4/bin/grep '^rsvg-convert version 2\.63\.4$'
tmp=/tmp/sst-rsvg-test.$$
umask 077
mkdir "$tmp"
trap 'rm -f "$tmp/test.svg" "$tmp/result.png"; rmdir "$tmp"' 0
cat > "$tmp/test.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="30" height="20">
  <rect fill="#227744" width="30" height="20"/>
</svg>
SVG
"$converter" -o "$tmp/result.png" "$tmp/test.svg"
test -s "$tmp/result.png"
# IHDR dimensions and PNG signature. Use bytes to avoid host endianness.
header=$(/usr/xpg4/bin/od -A n -t x1 -N 24 "$tmp/result.png" | /usr/xpg4/bin/tr -d '[:space:]')
test "$header" = 89504e470d0a1a0a0000000d494844520000001e00000014
echo '<svg>' | "$converter" >/dev/null 2>&1 && exit 1 || test "$?" = 1
echo 'PASS: rsvg-convert, PNG dimensions and malformed SVG rejection'
