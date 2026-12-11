"""由两份 R1 介质记录生成维修工位 M1 的中间状态。"""
from pathlib import Path
from struct import pack, unpack_from

BASE = Path(__file__).resolve().parent.parent
MEDIA = BASE / "media"


def input_legacy():
    return bytearray(int(value, 16) for value in
                     (MEDIA / "r1-rollover.mem").read_text(encoding="ascii").split())


def make_m1(name, change=None, tear=None):
    data = input_legacy()
    source = data[:256]
    first, base, count = unpack_from("<HHB", source, 2)
    origin = 512
    data[origin:origin+8] = b"M1" + pack("<HBBH", first, count, 0, 7)
    for cursor in range(count):
        addr = 16 + 14 * cursor
        raw = bytes(source[addr:addr+12])
        minute, = unpack_from("<H", source, addr+12)
        if cursor == change:
            raw = raw[:2] + bytes([raw[2] ^ 1]) + raw[3:]
        complete_data = raw + pack("<HH", (base+minute)&65535, (first+cursor)&65535)
        # 物理位内容和零位统计共同界定有效工位记录。
        encoded = complete_data + bytes([sum(8-value.bit_count() for value in complete_data), 0x5A])
        out = origin + 16 + 18 * cursor
        if cursor == tear:
            data[out:out+7] = encoded[:7]
            break
        data[out:out+18] = encoded
    (MEDIA / name).write_text("".join(f"{value:02x}\n" for value in data), encoding="ascii", newline="\n")


if __name__ == "__main__":
    make_m1("m1-equivalent.mem")
    make_m1("m1-mismatch-and-tear.mem", change=2, tear=8)
