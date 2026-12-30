#!/usr/bin/env python3
#
# SPDX-FileCopyrightText: 2026 zanfss0
# SPDX-License-Identifier: GPL-3.0-only
#
"""Adds a Qualcomm dt.img to an Android boot image with a version 0 header.

AOSP's mkbootimg cannot do this. The old Qualcomm layout stores the size of the
device tree blob in the field that later became the header version, and the blob
itself after the kernel, the ramdisk and the second stage.
"""

import argparse
import hashlib
import struct

MAGIC = b'ANDROID!'
DT_SIZE_OFFSET = 40
ID_OFFSET = 576


def add_dt(image: bytes, dt: bytes) -> bytes:
    if image[:8] != MAGIC:
        raise SystemExit('error: not an Android boot image')
    if not dt:
        raise SystemExit('error: empty dt image')

    kernel_size, _, ramdisk_size, _, second_size, _, _, page_size, version = (
        struct.unpack_from('<9I', image, 8)
    )
    if version != 0:
        raise SystemExit(f'error: header version {version}, expected 0')

    def padded(size: int) -> int:
        return (size + page_size - 1) // page_size * page_size

    sha = hashlib.sha1()
    offset = page_size
    for size in (kernel_size, ramdisk_size, second_size):
        sha.update(image[offset : offset + size])
        sha.update(struct.pack('<I', size))
        offset += padded(size)
    if len(image) != offset:
        raise SystemExit('error: unexpected data after the boot image')
    sha.update(dt)
    sha.update(struct.pack('<I', len(dt)))

    out = bytearray(image)
    struct.pack_into('<I', out, DT_SIZE_OFFSET, len(dt))
    struct.pack_into('32s', out, ID_OFFSET, sha.digest())
    out += dt.ljust(padded(len(dt)), b'\0')
    return bytes(out)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dt', required=True, help='dt.img to add')
    parser.add_argument('image', help='boot image, modified in place')
    args = parser.parse_args()

    with open(args.image, 'rb') as f:
        image = f.read()
    with open(args.dt, 'rb') as f:
        dt = f.read()
    result = add_dt(image, dt)
    with open(args.image, 'wb') as f:
        f.write(result)


if __name__ == '__main__':
    main()
