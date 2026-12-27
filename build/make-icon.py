#!/usr/bin/env python3
"""生成 CrushMonitor.app 的图标：蓝色圆角底板 + 白色聊天气泡 + 爱心。"""
import math
import sys

from PIL import Image, ImageDraw

S = 1024
out = sys.argv[1] if len(sys.argv) > 1 else "icon.png"

img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

# 圆角底板（macOS 图标四周留白的比例）
pad, radius = 64, 220
d.rounded_rectangle(
    [pad, pad, S - pad, S - pad], radius=radius, fill=(47, 125, 246, 255)
)

# 聊天气泡
d.rounded_rectangle([250, 290, 774, 650], radius=110, fill=(255, 255, 255, 255))
# 气泡尾巴
d.polygon([(372, 600), (372, 770), (520, 630)], fill=(255, 255, 255, 255))

# 爱心（心形参数方程）
pts = []
cx, cy, scale = 512, 474, 8.0
for i in range(0, 361):
    t = math.radians(i)
    x = 16 * math.sin(t) ** 3
    y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
    pts.append((cx + x * scale, cy - y * scale))
d.polygon(pts, fill=(232, 74, 106, 255))

img.save(out)
print(out)
