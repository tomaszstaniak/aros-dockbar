#!/usr/bin/env python3
"""Write the package's AROS PNG icons (.info) from the pictures in assets/icon.

Each holds a normal and a selected picture.

AROS reads a PNG whose icOn chunk carries the DiskObject attributes
(workbench/libs/icon/diskobjPNGio.c).

usage: make-icons.py OUTPUT_DIR [TOOLTYPE...]
"""
import struct
import sys
import zlib
from pathlib import Path

ASSETS = Path(__file__).resolve().parent.parent / "assets" / "icon"

ATTR_DRAWERX, ATTR_DRAWERY = 0x80001003, 0x80001004
ATTR_DRAWERWIDTH, ATTR_DRAWERHEIGHT = 0x80001005, 0x80001006
ATTR_STACKSIZE, ATTR_DEFAULTTOOL = 0x80001009, 0x8000100A
ATTR_TOOLTYPE = 0x8000100B
ATTR_TYPE, ATTR_FRAMELESS = 0x8000100F, 0x80001010
WBDRAWER, WBTOOL, WBPROJECT = 2, 3, 4


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def icon_chunk(attrs):
    body = b""
    for tag, value in attrs:
        body += struct.pack(">I", tag)
        body += value.encode("latin-1") + b"\0" if isinstance(value, str) else struct.pack(">I", value)
    return chunk(b"icOn", body)


def two_state_icon(name, attrs):
    """An icon of two PNG files: the selected picture follows the normal one."""
    out = b""
    for suffix in ("", "-selected"):
        path = ASSETS / f"{name}{suffix}.png"
        data = path.read_bytes()
        if (data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR" or data[-8:-4] != b"IEND"):
            sys.exit(f"{path}: not a PNG")
        out += data[:33] + icon_chunk(attrs) + data[33:]
    return out


def main():
    out = Path(sys.argv[1])
    # Optional extra tool types for the program icon, e.g. LOG=RAM:dock.log
    # for a diagnostic build; the release icons carry none.
    extra = [(ATTR_TOOLTYPE, t) for t in sys.argv[2:]]
    out.mkdir(parents=True, exist_ok=True)
    drawer = [(ATTR_TYPE, WBDRAWER), (ATTR_FRAMELESS, 1),
              (ATTR_DRAWERX, 80), (ATTR_DRAWERY, 80),
              (ATTR_DRAWERWIDTH, 460), (ATTR_DRAWERHEIGHT, 220)]
    text = [(ATTR_TYPE, WBPROJECT), (ATTR_FRAMELESS, 1),
            (ATTR_DEFAULTTOOL, "SYS:Utilities/MultiView")]
    tool = [(ATTR_TYPE, WBTOOL), (ATTR_STACKSIZE, 65536), (ATTR_FRAMELESS, 1)] + extra
    for name, picture, attrs in (("drawer", "drawer", drawer), ("ReadMe", "text", text),
                                 ("Dockbar", "dockbar", tool)):
        (out / f"{name}.info").write_bytes(two_state_icon(picture, attrs))
        print(out / f"{name}.info")


if __name__ == "__main__":
    main()
