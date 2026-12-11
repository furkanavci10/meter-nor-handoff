"""展示 R1 旧格式摘要在一次介质擦除中的可观察局限。"""
from binascii import crc32
from struct import pack

HEADER = b"R1" + pack("<HHBB", 0, 1430, 1, 0x5A)
BEFORE = bytes(14)
AFTER = bytes.fromhex("41 06 71 db 01 00 00 00 00 00 00 00 00 00")


if __name__ == "__main__":
    original = crc32(HEADER + BEFORE)
    restored_bits_only = all((earlier | later) == later for earlier, later in zip(BEFORE, AFTER))
    after_cut = crc32(HEADER + AFTER)
    if not restored_bits_only or BEFORE == AFTER or original != after_cut:
        raise SystemExit("样本与旧介质约定不符")
    print(f"原始记录 {BEFORE.hex()} CRC={original:08x}")
    print(f"擦除残余 {AFTER.hex()} CRC={after_cut:08x}")
