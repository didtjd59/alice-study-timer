"""PWA 아이콘 생성 — 표준 라이브러리만 사용 (zlib + struct로 PNG 직접 작성)."""
import math
import struct
import zlib

BG = (255, 255, 255)       # 화이트 배경
FACE = (17, 17, 17)        # 블랙 시계 면
WEDGE = (255, 255, 255)    # 웨지 (화이트)
CROWN = (17, 17, 17)


def render(size, ss=3):
    """size x size RGBA 픽셀 생성, ss배 슈퍼샘플링으로 안티앨리어싱."""
    n = size * ss
    cx, cy = n / 2, n * 0.54
    r_face = n * 0.34
    r_wedge = r_face * 0.82
    crown_w, crown_h = n * 0.10, n * 0.07
    crown_top = cy - r_face - crown_h * 1.15
    corner = n * 0.20  # 배경 라운드 코너

    px = bytearray(size * size * 4)
    for y in range(size):
        for x in range(size):
            acc = [0, 0, 0, 0]
            for sy in range(ss):
                for sx in range(ss):
                    fx, fy = x * ss + sx + 0.5, y * ss + sy + 0.5
                    # 라운드 사각형 배경
                    dx = max(corner - fx, fx - (n - corner), 0)
                    dy = max(corner - fy, fy - (n - corner), 0)
                    if dx * dx + dy * dy > corner * corner:
                        continue  # 투명
                    c = BG
                    ddx, ddy = fx - cx, fy - cy
                    d = math.hypot(ddx, ddy)
                    if d <= r_face:
                        c = FACE
                        if d <= r_wedge:
                            ang = math.degrees(math.atan2(ddx, -ddy)) % 360
                            if ang <= 30:  # 12시부터 30도 = 5분
                                c = WEDGE
                        # 중심점
                        if d <= n * 0.018:
                            c = BG
                    # 스톱워치 크라운
                    elif (abs(fx - cx) <= crown_w / 2 and crown_top <= fy <= crown_top + crown_h):
                        c = CROWN
                    acc[0] += c[0]; acc[1] += c[1]; acc[2] += c[2]; acc[3] += 255
            k = (y * size + x) * 4
            m = ss * ss
            px[k] = acc[0] // m
            px[k + 1] = acc[1] // m
            px[k + 2] = acc[2] // m
            px[k + 3] = acc[3] // m
    return bytes(px)


def write_png(path, size, rgba):
    def chunk(tag, data):
        c = tag + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c))

    raw = b"".join(b"\x00" + rgba[y * size * 4:(y + 1) * size * 4] for y in range(size))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(raw, 9)))
        f.write(chunk(b"IEND", b""))


for s in (192, 512):
    write_png(f"icon-{s}.png", s, render(s))
    print(f"icon-{s}.png OK")
