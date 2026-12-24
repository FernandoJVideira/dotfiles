"""Copy a font file and mark the copy as monospaced: mark-monospaced.py FONT COPY

Kitty skips fonts without this mark on macOS, and Dank Mono lacks it although its characters are equally wide.
"""
import struct
import sys

font = bytearray(open(sys.argv[1], "rb").read())


def get(at):
    return struct.unpack_from(">I", font, at)[0]


def add(at, amount):
    struct.pack_into(">I", font, at, (get(at) + amount) % 2**32)


# The list of tables: name, checksum, offset, length
entries = {}
for i in range(struct.unpack_from(">H", font, 4)[0]):
    at = 12 + 16 * i
    entries[bytes(font[at : at + 4])] = at

fixed_pitch = get(entries[b"post"] + 8) + 12
if get(fixed_pitch) == 0:
    add(fixed_pitch, 1)
    add(entries[b"post"] + 4, 1)  # this table's checksum
    add(get(entries[b"head"] + 8) + 8, -2)  # the whole file's: the mark and the checksum above both count

open(sys.argv[2], "wb").write(font)
