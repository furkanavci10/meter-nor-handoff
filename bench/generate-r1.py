"""按旧维护板的 R1 介质格式生成合成的巡检镜像。"""
from pathlib import Path
from binascii import crc32
from struct import pack

ROOT = Path(__file__).resolve().parent.parent
RECORD_BYTES = 14


def make_segment(first, base, count, sealed=True, damaged=False):
    header = b"R1" + pack("<HHBB", first, base, count, 0x5A)
    records = bytearray()
    for offset in range(count):
        payload = bytes((first + 17 * offset + 23 * lane) & 255 for lane in range(12))
        records.extend(payload + pack("<H", 5 + 3 * offset))
    contents = bytearray(b"\xff" * 256)
    contents[:8] = header
    contents[16:16 + len(records)] = records
    contents[240:244] = pack("<I", crc32(header + records))
    if sealed:
        contents[248:252] = b"\xa5\x5a\x3c\xc3"
    if damaged:
        residue = crc32(header + records)
        erased_bit = next(index for index in range(32) if not (residue & (1 << index)))
        contents[240:244] = pack("<I", residue | (1 << erased_bit))
    return contents


def save(name, two):
    data = b"".join(two) + b"\xff" * 512
    path = ROOT / "media" / name
    path.write_text("".join(f"{value:02x}\n" for value in data), encoding="ascii", newline="\n")


if __name__ == "__main__":
    save("r1-rollover.mem", (make_segment(65527, 1400, 9), make_segment(0, 1430, 9)))
    save("r1-partial-erase.mem", (make_segment(65527, 1400, 9, damaged=True),
                                 make_segment(0, 1430, 9, sealed=False)))
