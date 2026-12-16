#!/usr/bin/env python3
"""Patch Wine's locale.nls so that no culture reports an empty display name.

Wine's CLDR based locale data contains a few cultures (apc, hrx, isv, mhn, mrh,
mww, skr, suz, xdq and their regional variants) whose English and/or native
names are empty ("" or " (Syria)"). StaxRip detects languages by checking
whether a file path *contains* a culture's English/native name; an empty name
matches every path, so audio tracks without language got tagged as "apc".

The fix points the empty name fields of those cultures to an existing string of
the same culture (its locale name, e.g. "apc-SY"), so the file size and every
other offset stay unchanged.

Layout: dlls/kernelbase/locale.c and include/winternl.h (NLS_LOCALE_HEADER,
NLS_LOCALE_DATA). Strings: offsets in WCHAR units, each string is
[WCHAR length][chars...][0].
"""
import struct
import sys

# NLS_LOCALE_DATA field offsets
SNAME = 0x000
SENGLANGUAGE = 0x088
SNATIVELANGNAME = 0x08C
SENGDISPLAYNAME = 0x0EC
SNATIVEDISPLAYNAME = 0x0F0


def main(path):
    data = bytearray(open(path, "rb").read())

    locales = struct.unpack_from("<I", data, 0x10)[0]          # header->locales
    (nb_locales, locale_size, locales_offset) = struct.unpack_from("<HHI", data, locales + 0x20)
    strings_offset = struct.unpack_from("<I", data, locales + 0x40)[0]
    strings = locales + strings_offset

    def read_str(pos):
        n = struct.unpack_from("<H", data, strings + pos * 2)[0]
        return data[strings + pos * 2 + 2: strings + pos * 2 + 2 + n * 2].decode("utf-16-le")

    def is_bad(s):
        s = s.strip()
        return s == "" or s.startswith("(")

    patched = []
    for i in range(nb_locales):
        base = locales + locales_offset + i * locale_size
        sname = struct.unpack_from("<I", data, base + SNAME)[0]
        name = read_str(sname)
        changes = []
        for field in (SENGLANGUAGE, SNATIVELANGNAME, SENGDISPLAYNAME, SNATIVEDISPLAYNAME):
            pos = struct.unpack_from("<I", data, base + field)[0]
            if is_bad(read_str(pos)) and name:
                struct.pack_into("<I", data, base + field, sname)
                changes.append(hex(field))
        if changes:
            patched.append(f"{name or '<invariant>'}: {', '.join(changes)}")

    open(path, "wb").write(data)
    print(f"patched {len(patched)} locales in {path}")
    for p in patched:
        print("  " + p)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: patch-locale-nls.py <wine>/share/wine/nls/locale.nls")
    main(sys.argv[1])
