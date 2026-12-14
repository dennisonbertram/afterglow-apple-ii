#!/usr/bin/env python3
"""Pack AFTERGLOW sectors into a raw 143,360-byte DOS-order disk image."""

import argparse
from pathlib import Path
from typing import Optional, Sequence


SECTOR_SIZE = 256
SECTORS_PER_TRACK = 16
TRACK_SIZE = SECTOR_SIZE * SECTORS_PER_TRACK
TRACK_COUNT = 35
IMAGE_SIZE = TRACK_SIZE * TRACK_COUNT
BOOT_SIZE = SECTOR_SIZE
PAYLOAD_TRACKS = 6
PAYLOAD_SIZE = PAYLOAD_TRACKS * TRACK_SIZE

# Disk II physical sector number -> DOS 3.3 sector index in a .dsk track.
DOS_SECTOR_FOR_PHYSICAL = (0, 7, 14, 6, 13, 5, 12, 4, 11, 3, 10, 2, 9, 1, 8, 15)
# The loader reads even sectors first, then odd sectors.  This gives the
# decoder time to process a sector before the next sector arrives.
PHYSICAL_SECTOR_ORDER = (0, 2, 4, 6, 8, 10, 12, 14, 1, 3, 5, 7, 9, 11, 13, 15)


def build_disk_image(boot_sector: bytes, payload: bytes) -> bytes:
    """Return a 35-track DOS-order image with boot and payload sectors placed."""
    if len(boot_sector) != BOOT_SIZE:
        raise ValueError("boot sector must be exactly 256 bytes")
    if boot_sector[0] != 1:
        raise ValueError("boot sector byte at $0800 must be 1 for one-sector ROM reads")
    if len(payload) > PAYLOAD_SIZE:
        raise ValueError("payload must fit in 96 sectors (24 KiB)")

    padded_payload = payload.ljust(PAYLOAD_SIZE, b"\x00")
    image = bytearray(IMAGE_SIZE)
    image[0:BOOT_SIZE] = boot_sector

    # Place payload pages at the DOS-order positions for the loader's physical
    # sector schedule, so each page arrives in sequence at $6000..$BFFF.
    for track in range(1, PAYLOAD_TRACKS + 1):
        for page_in_track, physical_sector in enumerate(PHYSICAL_SECTOR_ORDER):
            dos_sector = DOS_SECTOR_FOR_PHYSICAL[physical_sector]
            page = (track - 1) * SECTORS_PER_TRACK + page_in_track
            source = page * SECTOR_SIZE
            destination = track * TRACK_SIZE + dos_sector * SECTOR_SIZE
            image[destination : destination + SECTOR_SIZE] = padded_payload[
                source : source + SECTOR_SIZE
            ]

    return bytes(image)


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("boot", type=Path, help="256-byte boot.bin")
    parser.add_argument("payload", type=Path, help="AFTERGLOW payload, up to 24 KiB")
    parser.add_argument("output", type=Path, help="output .dsk path")
    args = parser.parse_args(argv)

    image = build_disk_image(args.boot.read_bytes(), args.payload.read_bytes())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(image)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
