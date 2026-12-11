"""读取旧板介质的两个原生扇区，供现场校验交接数据。"""
from binascii import crc32
from pathlib import Path
from struct import unpack_from
from sys import argv

SEAL = b"\xa5\x5a\x3c\xc3"


def inspect(data, base):
    part = data[base:base+256]
    if part[0:2] != b"R1" or part[7] != 0x5A:
        return "无 R1 头"
    start, minutes, count = unpack_from("<HHB", part, 2)
    if part[248:252] != SEAL:
        return "未封存"
    if count < 1 or count > 9:
        return "段长无效"
    entries = part[16:16+count*14]
    stored_crc, = unpack_from("<I", part, 240)
    if crc32(part[0:8] + entries) != stored_crc:
        return "CRC 不符"
    first_delta, = unpack_from("<H", entries, 12)
    last_delta, = unpack_from("<H", entries, (count-1)*14 + 12)
    return (f"编号 {start}..{(start+count-1)&65535}，分钟 "
            f"{(minutes+first_delta)&65535}..{(minutes+last_delta)&65535}")


if __name__ == "__main__":
    file = Path(argv[1])
    data = bytes(int(value, 16) for value in file.read_text(encoding="ascii").split())
    if len(data) != 1024:
        raise SystemExit(f"介质长度 {len(data)}")
    for index in range(2):
        print(f"R1[{index}] {inspect(data, index*256)}")
