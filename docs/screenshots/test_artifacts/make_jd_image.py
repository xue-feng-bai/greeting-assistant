"""生成一张模拟 BOSS 直聘岗位页的截图 PNG（1080x2400）。"""
from PIL import Image, ImageDraw, ImageFont
import sys
from pathlib import Path

# 找 CJK 字体（managed runtime 自带，或系统字体）
candidates = [
    "/System/Library/Fonts/PingFang.ttc",
    "/System/Library/Fonts/STHeiti Light.ttc",
    "/System/Library/Fonts/Hiragino Sans GB.ttc",
]
font_path = None
for c in candidates:
    if Path(c).exists():
        font_path = c
        break
if font_path is None:
    # managed runtime bundled fonts
    rt = Path(sys.executable).parent.parent.parent
    found = list(rt.rglob("*.ttf")) + list(rt.rglob("*.otf")) + list(rt.rglob("*.ttc"))
    cjk = [f for f in found if any(k in f.name.lower() for k in ("cjk", "noto", "wqy", "han"))]
    font_path = str(cjk[0] if cjk else found[0])
print("font:", font_path)

W, H = 1080, 2400
img = Image.new("RGB", (W, H), "#FFFFFF")
d = ImageDraw.Draw(img)

def font(size):
    return ImageFont.truetype(font_path, size)

# 顶部状态栏区域（模拟）
d.rectangle([0, 0, W, 100], fill="#F5F6F7")
d.text((40, 30), "9:41", font=font(36), fill="#333333")

# 岗位标题区
d.text((48, 150), "高级Android开发工程师", font=font(64), fill="#1A1A1A")
d.text((48, 250), "25-50K·16薪", font=font(52), fill="#FF6A00")
d.text((48, 340), "北京·朝阳区·望京  |  5-10年  |  本科", font=font(36), fill="#666666")

# 公司卡片
d.rounded_rectangle([40, 430, W - 40, 580], radius=16, fill="#F7F8FA")
d.text((70, 465), "星辰科技有限公司", font=font(44), fill="#1A1A1A")
d.text((70, 525), "移动互联网·D轮·500-2000人", font=font(32), fill="#888888")

# 分割线 + 职位详情标题
d.line([0, 640, W, 640], fill="#EEEEEE", width=2)
d.text((48, 680), "职位详情", font=font(48), fill="#1A1A1A")

jd_lines = [
    "岗位职责：",
    "1、负责公司招聘类 App Android 端的架构设计与核心模块开发；",
    "2、主导 IM 即时通讯模块的性能优化，消息到达率提升至 99.5%；",
    "3、与产品、算法团队协作，落地智能推荐匹配的端侧能力；",
    "4、负责团队代码评审与技术文档建设，带 3 人小组。",
    "",
    "任职要求：",
    "1、5 年以上 Android 开发经验，精通 Kotlin、Java，熟悉 Jetpack 组件；",
    "2、熟悉 MVVM 架构，有大型 App 组件化、插件化实践经验；",
    "3、熟悉性能优化：启动优化、内存治理、卡顿监控有实际案例；",
    "4、有 IM、音视频或招聘行业经验者优先；",
    "5、具备良好的沟通能力和 Owner 意识，能推动跨团队协作。",
    "",
    "加分项：",
    "熟悉 Flutter 跨端开发，有开源项目或技术博客者优先。",
]
y = 760
for line in jd_lines:
    d.text((48, y), line, font=font(38), fill="#333333")
    y += 68

# 底部按钮（模拟 BOSS 直聘的立即沟通）
d.rounded_rectangle([40, H - 200, W - 40, H - 100], radius=50, fill="#00BEBD")
tw = d.textlength("立即沟通", font=font(48))
d.text(((W - tw) / 2, H - 180), "立即沟通", font=font(48), fill="#FFFFFF")

out = "/Users/feng/Desktop/项目开发/安卓手机-招聘软件打招呼/test_artifacts/jd_mock.png"
img.save(out)
print("saved:", out)
