# 灰松林重设计草图：三层台地 + 开局小区域。纯线稿，供审核。
# 坐标系：y 向下（北在上），最后用反转 y 轴渲染。
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.font_manager as fm
from matplotlib.patches import Ellipse
import numpy as np
import random

cjk = None
for name in ("Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Source Han Sans SC"):
    if any(f.name == name for f in fm.fontManager.ttflist):
        cjk = name
        break
if cjk:
    plt.rcParams["font.family"] = cjk
plt.rcParams["axes.unicode_minus"] = False

random.seed(42)
INK = "#2b2620"
PAPER = "#f2ecdc"
LOCK = "#8a7f68"
RED = "#a03c2a"

fig, ax = plt.subplots(figsize=(13.2, 9.2), dpi=100)
fig.patch.set_facecolor(PAPER)
ax.set_facecolor(PAPER)
ax.set_xlim(0, 232)
ax.set_ylim(172, 0)  # 反转：y 向下，北在图上部
ax.axis("off")


def wobbly(pts, amp=1.2, seg=10):
    out = []
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        for s in range(seg):
            t = s / seg
            x = x0 + (x1 - x0) * t + random.uniform(-amp, amp)
            y = y0 + (y1 - y0) * t + random.uniform(-amp, amp)
            out.append((x, y))
    out.append(pts[-1])
    return np.array(out)


def line(pts, lw=1.6, color=INK, ls="-", amp=0.9, z=3):
    p = wobbly(pts, amp=amp)
    ax.plot(p[:, 0], p[:, 1], lw=lw, color=color, ls=ls, solid_capstyle="round", zorder=z)
    return p


def cliff(pts, tick_side=1, tick_every=7, tick_len=4.5, lw=2.0, color=INK, z=4, ls="-"):
    """悬崖线：齿朝低处。tick_side 配合未反转坐标手算"""
    p = wobbly(pts, amp=0.7, seg=8)
    ax.plot(p[:, 0], p[:, 1], lw=lw, color=color, ls=ls, zorder=z)
    d = np.gradient(p, axis=0)
    L = np.hypot(d[:, 0], d[:, 1])
    L[L == 0] = 1
    n = np.stack([d[:, 1] / L, -d[:, 0] / L], axis=1) * tick_side
    for i in range(2, len(p) - 2, tick_every):
        q = p[i]
        ax.plot([q[0], q[0] + n[i, 0] * tick_len], [q[1], q[1] + n[i, 1] * tick_len],
                lw=1.1, color=color, zorder=z)


def road(center_pts, width=5.0, lw=1.3, color=INK, z=2):
    p = wobbly(center_pts, amp=0.8, seg=12)
    d = np.gradient(p, axis=0)
    L = np.hypot(d[:, 0], d[:, 1])
    L[L == 0] = 1
    n = np.stack([d[:, 1] / L, -d[:, 0] / L], axis=1) * width * 0.5
    ax.plot(p[:, 0] + n[:, 0], p[:, 1] + n[:, 1], lw=lw, color=color, zorder=z)
    ax.plot(p[:, 0] - n[:, 0], p[:, 1] - n[:, 1], lw=lw, color=color, zorder=z)


def trees(cx, cy, r, n, color=INK, z=2):
    for _ in range(n):
        x = cx + random.uniform(-r, r)
        y = cy + random.uniform(-r * 0.7, r * 0.7)
        s = random.uniform(1.6, 2.8)
        ax.plot([x - s, x, x + s, x - s], [y - s * 0.8, y + s, y - s * 0.8, y - s * 0.8],
                lw=0.9, color=color, zorder=z)


def label(x, y, text, size=11, color=INK, ha="center", z=6, bold=True, rot=0):
    ax.text(x, y, text, size=size, color=color, ha=ha, va="center", zorder=z,
            rotation=rot, fontweight="bold" if bold else "normal")


# ---------- 地图外框 ----------
line([(4, 6), (100, 3), (196, 5), (226, 8), (228, 90), (226, 164),
      (150, 168), (60, 166), (6, 162), (4, 6)], lw=2.2, amp=1.0, z=3)

# ---------- 悬崖 1：西台地 → 谷地（谷地在东，低；齿朝东） ----------
cliff([(96, 44), (99, 66), (95, 88), (99, 108), (94, 128), (98, 148), (96, 163)], tick_side=1)

# ---------- 悬崖 2：北高地 → 谷地（谷地在南，低；齿朝南） ----------
cliff([(98, 42), (126, 39), (152, 43), (178, 38), (204, 42), (224, 40)], tick_side=-1)

# ---------- 悬崖 3：西台地 → 北高地（北高地在北；齿朝北=西台地侧为低） ----------
cliff([(94, 42), (95.5, 24), (94, 6)], tick_side=1, tick_every=6)

# ---------- 谷地池塘 ----------
ax.add_patch(Ellipse((148, 84), 34, 18, fill=False, lw=1.4, edgecolor=INK, zorder=2))
ax.add_patch(Ellipse((148, 84), 24, 11, fill=False, lw=0.9, edgecolor=INK, zorder=2))
label(148, 84, "水潭", size=10)

# ---------- 西台地道路（环路） ----------
road([(6, 84), (26, 82), (48, 80)])
road([(48, 80), (44, 58), (34, 40), (28, 26), (40, 16), (62, 18), (72, 34), (70, 56), (60, 72), (48, 80)])
road([(48, 80), (52, 102), (44, 124), (34, 140), (48, 152), (70, 148), (78, 128), (74, 104), (60, 88), (48, 80)])
road([(70, 56), (84, 50), (90, 46)])

# ---------- 谷地小路（灰=后续） ----------
road([(100, 150), (120, 140), (140, 128), (156, 116), (164, 100)], lw=1.1, color=LOCK)
road([(164, 100), (176, 84), (196, 74), (216, 64)], lw=1.1, color=LOCK)

# ---------- 北高地小路（灰） ----------
road([(100, 26), (130, 22), (160, 24), (190, 22), (218, 24)], lw=1.1, color=LOCK)

# ---------- 出口 ----------
ax.annotate("", xy=(2, 84), xytext=(16, 84), arrowprops=dict(arrowstyle="-|>", lw=2.4, color=INK), zorder=6)
label(12, 92, "回洛城", size=11)
ax.annotate("", xy=(120, 168), xytext=(120, 154), arrowprops=dict(arrowstyle="-|>", lw=2.0, color=LOCK), zorder=6)
label(120, 149, "南口（锁）", size=10, color=LOCK)
ax.annotate("", xy=(228, 24), xytext=(214, 24), arrowprops=dict(arrowstyle="-|>", lw=2.0, color=LOCK), zorder=6)
label(207, 31, "东口（锁）", size=10, color=LOCK)

# ---------- 塌方挡路 ----------
for dx in (-3.5, 0, 3.5):
    ax.plot([93 + dx - 2.5, 93 + dx + 2.5], [40, 46], lw=2.2, color=INK, zorder=6)
    ax.plot([93 + dx - 2.5, 93 + dx + 2.5], [46, 40], lw=2.2, color=INK, zorder=6)
label(112, 52, "塌方坡道\n（开局挡死）", size=10, ha="left")

# ---------- 断口 ----------
ax.plot([96, 104], [116, 120], lw=1.6, color=INK, ls=(0, (2, 2)), zorder=5)
ax.annotate("", xy=(105, 121), xytext=(99, 115), arrowprops=dict(arrowstyle="-|>", lw=1.6, color=INK), zorder=6)
label(124, 116, "断口\n（后续跳下抄近路）", size=10, ha="left")

# ---------- 石阶遗迹 ----------
for i in range(4):
    y = 46 + i * 3.2
    ax.plot([168 - i * 0.8, 176 + i * 0.8], [y, y], lw=1.6, color=LOCK, zorder=5)
label(192, 54, "塌了的石阶\n（后续修好上下）", size=10, ha="left", color=LOCK)

# ---------- 怪物（从上到下 ①②③） ----------
label(46, 24, "怪", size=12)
label(46, 31, "猎犬①", size=9, bold=False)
label(76, 62, "怪", size=12)
label(76, 69, "猎犬②", size=9, bold=False)
label(56, 140, "怪", size=12)
label(56, 147, "猎犬③", size=9, bold=False)
label(150, 122, "★", size=15)
label(150, 131, "头目老巢（后续）", size=9, bold=False)

# ---------- 植被 ----------
trees(16, 16, 11, 7)
trees(84, 12, 9, 5)
trees(16, 150, 12, 8)
trees(84, 146, 9, 5)
trees(30, 108, 7, 4)
trees(140, 16, 16, 10)
trees(200, 12, 14, 8)
trees(122, 108, 9, 4, color=LOCK)
trees(200, 120, 12, 6, color=LOCK)

# ---------- 区域标注 ----------
label(48, 40, "西 台 地", size=16)
label(48, 48, "（高 · 开局区）", size=10, bold=False)
label(160, 66, "中 央 谷 地", size=15, color=LOCK)
label(160, 73, "（低 · 后续）", size=10, color=LOCK, bold=False)
label(160, 12, "北 高 地", size=13, color=LOCK)
label(160, 18, "（最高 · 后续）", size=9, color=LOCK, bold=False)

# ---------- 开局范围红虚线框 ----------
bx, by, bw, bh = 6, 6, 88, 158
n_dash = 46
per = 2 * (bw + bh)
def edge_point(t):
    d = t * per
    if d < bw: return (bx + d, by)
    d -= bw
    if d < bh: return (bx + bw, by + d)
    d -= bh
    if d < bw: return (bx + bw - d, by + bh)
    d -= bw
    return (bx, by + bh - d)
for i in range(n_dash):
    p0, p1 = edge_point(i / n_dash), edge_point((i + 0.55) / n_dash)
    ax.plot([p0[0], p1[0]], [p0[1], p1[1]], lw=1.4, color=RED, zorder=5)
label(48, 160, "开局可探索：打 3 只怪 → 回城", size=11, color=RED)

# ---------- 标题与图例 ----------
ax.text(8, 2.5, "灰松林 · 重设计草图（三层台地）", size=15, color=INK, fontweight="bold", va="center")
ax.text(8, 169.5,
        "图例：粗线带齿 = 悬崖（齿朝低处）   双线 = 道路   灰线 = 后续区域   "
        "「怪」= 猎犬   ★ = 头目   X形 = 塌方挡路   红虚线 = 开局范围",
        size=10.5, color=INK, va="center")

plt.subplots_adjust(left=0.01, right=0.99, top=0.99, bottom=0.01)
out = r"D:\workspace\wuqi-pixel\docs\forest-redesign-sketch.png"
plt.savefig(out, facecolor=PAPER, bbox_inches="tight", pad_inches=0.15)
print("saved", out)
