"""对维修工位盘面作只读检查，列出物理有效的复制证据。"""
from pathlib import Path
from struct import unpack_from
from sys import argv


def read_media(file):
    return bytes(int(value, 16) for value in
                 file.read_text(encoding="ascii").split())


if __name__ == "__main__":
    media = read_media(Path(argv[1]))
    segment = media[512:768]
    if segment[:2] != b"M1":
        raise SystemExit("无工位文件头")
    first, count, source, epoch = unpack_from("<HBBH", segment, 2)
    print(f"工位世代 {epoch}，来源扇区 {source}，首编号 {first}，槽位 {count}")
    original = media[source*256:(source+1)*256]
    original_minute, = unpack_from("<H", original, 4)
    for cursor in range(count):
        record = segment[16+18*cursor:34+18*cursor]
        if record[17] != 0x5A or record[16] != sum(8-byte.bit_count() for byte in record[:16]):
            print(f"槽位 {cursor} 物理不完整")
            continue
        expected = original[16+14*cursor:30+14*cursor]
        minute, seq = unpack_from("<HH", record, 12)
        delta, = unpack_from("<H", expected, 12)
        state = "一致" if (record[:12] == expected[:12]
                           and seq == (first+cursor)&65535
                           and minute == (original_minute+delta)&65535) else "内容冲突"
        print(f"编号 {seq}，分钟 {minute}，{state}")
