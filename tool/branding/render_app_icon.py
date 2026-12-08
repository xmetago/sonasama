#!/usr/bin/env python3
"""WhoBoom ikon, açılış görseli ve Play görsellerini üretir.

Yeni paket gerekmez. Pillow yeter.

    python tool/branding/render_app_icon.py

Çıktılar depodaki mevcut yolların üzerine yazılır. Tasarımcı ikonu
geldiğinde aynı dosya adlarını değiştirmek yeter; betik yalnızca
yer tutucu monogramı yeniler. Ayrıntı: docs/BRANDING.md
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BRAND = (0x34, 0xDF, 0xAE, 255)
BRAND_RGB = BRAND[:3]
WHITE = (255, 255, 255, 255)

ANDROID_LEGACY = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}
ANDROID_FOREGROUND = {
    "mipmap-mdpi": 108,
    "mipmap-hdpi": 162,
    "mipmap-xhdpi": 216,
    "mipmap-xxhdpi": 324,
    "mipmap-xxxhdpi": 432,
}
SPLASH = {
    "drawable-mdpi": 144,
    "drawable-hdpi": 216,
    "drawable-xhdpi": 288,
    "drawable-xxhdpi": 432,
    "drawable-xxxhdpi": 576,
}

FONT_CANDIDATES = [
    ROOT / "lib" / "fonts" / "cocon_regular.otf",
    Path("/usr/share/fonts/truetype/macos/Inter-Bold.ttf"),
    Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
    Path("C:/Windows/Fonts/arialbd.ttf"),
    Path("C:/Windows/Fonts/segoeuib.ttf"),
]


def _font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in FONT_CANDIDATES:
        if path.is_file():
            return ImageFont.truetype(str(path), size=size)
    return ImageFont.load_default()


def _paste_w(canvas: Image.Image, box: tuple[int, int, int, int]) -> None:
    """Kalın beyaz W. Kutu içinde optik olarak ortalanır."""
    left, top, right, bottom = box
    width = max(1, right - left)
    height = max(1, bottom - top)
    probe = ImageDraw.Draw(Image.new("RGBA", (8, 8)))
    size = max(height, 8)
    font = _font(size)
    bbox = probe.textbbox((0, 0), "W", font=font)
    glyph_w = max(1, bbox[2] - bbox[0])
    glyph_h = max(1, bbox[3] - bbox[1])
    scale = min(width / glyph_w, height / glyph_h)
    draw_size = max(8, int(size * scale))
    font = _font(draw_size)
    bbox = probe.textbbox((0, 0), "W", font=font)
    glyph_w = max(1, bbox[2] - bbox[0])
    glyph_h = max(1, bbox[3] - bbox[1])
    layer = Image.new("RGBA", (glyph_w + 4, glyph_h + 4), (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((2 - bbox[0], 2 - bbox[1]), "W", font=font, fill=WHITE)
    x = left + (width - layer.width) // 2
    y = top + (height - layer.height) // 2
    canvas.alpha_composite(layer, (x, y))


def _render(size: int, *, rounded: bool, mark_only: bool, safe: bool) -> Image.Image:
    scale = 4
    canvas_size = size * scale
    image = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    if not mark_only:
        if rounded:
            radius = int(canvas_size * 0.22)
            draw.rounded_rectangle(
                (0, 0, canvas_size - 1, canvas_size - 1),
                radius=radius,
                fill=BRAND,
            )
        else:
            draw.rectangle((0, 0, canvas_size - 1, canvas_size - 1), fill=BRAND)
    if safe:
        # 108 dp tuvalde görünür güvenli alan yaklaşık 66 dp.
        inset = int(canvas_size * (1 - 66 / 108) / 2)
        inner = canvas_size - 2 * inset
        pad = int(inner * 0.12)
        box = (inset + pad, inset + pad, canvas_size - inset - pad, canvas_size - inset - pad)
    else:
        pad = int(canvas_size * 0.18)
        box = (pad, pad, canvas_size - pad, canvas_size - pad)
    _paste_w(image, box)
    return image.resize((size, size), Image.Resampling.LANCZOS)


def _flatten(image: Image.Image) -> Image.Image:
    out = Image.new("RGB", image.size, BRAND_RGB)
    out.paste(image, mask=image.split()[-1])
    return out


def _save(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG", optimize=True)


def _android_res() -> Path:
    return ROOT / "android" / "app" / "src" / "main" / "res"


def _write_android() -> None:
    res = _android_res()
    for folder, size in ANDROID_LEGACY.items():
        _save(_render(size, rounded=True, mark_only=False, safe=False), res / folder / "ic_launcher.png")
    for folder, size in ANDROID_FOREGROUND.items():
        _save(_render(size, rounded=False, mark_only=True, safe=True), res / folder / "ic_launcher_foreground.png")
    for folder, size in SPLASH.items():
        _save(_render(size, rounded=False, mark_only=True, safe=False), res / folder / "splash_icon.png")

    anydpi = res / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
""",
        encoding="utf-8",
    )
    _ensure_launcher_color(res / "values" / "colors.xml")


def _ensure_launcher_color(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    snippet = '    <color name="ic_launcher_background">#34DFAE</color>\n'
    if not path.is_file():
        path.write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
            f"{snippet}</resources>\n",
            encoding="utf-8",
        )
        return
    text = path.read_text(encoding="utf-8")
    if 'name="ic_launcher_background"' in text:
        start = text.index('name="ic_launcher_background"')
        open_end = text.index(">", start) + 1
        close = text.index("</color>", open_end)
        text = text[:open_end] + "#34DFAE" + text[close:]
    else:
        text = text.replace("</resources>", f"{snippet}</resources>")
    path.write_text(text, encoding="utf-8")


def _write_splash_xml() -> None:
    xml = """<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/ic_launcher_background" />
    <item>
        <bitmap
            android:gravity="center"
            android:src="@drawable/splash_icon" />
    </item>
</layer-list>
"""
    res = _android_res()
    for folder in ("drawable", "drawable-v21"):
        path = res / folder / "launch_background.xml"
        if path.parent.is_dir() or folder == "drawable":
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(xml, encoding="utf-8")


def _write_store() -> None:
    branding = ROOT / "assets" / "branding"
    _save(_render(1024, rounded=True, mark_only=False, safe=False), branding / "app_icon_1024.png")
    _save(_flatten(_render(512, rounded=False, mark_only=False, safe=False)), branding / "play_store_icon_512.png")

    graphic = Image.new("RGBA", (1024, 500), BRAND)
    icon = _render(300, rounded=False, mark_only=True, safe=False)
    icon_x = 88
    icon_y = (500 - 300) // 2
    graphic.alpha_composite(icon, (icon_x, icon_y))
    graphic = graphic.convert("RGB")
    draw = ImageDraw.Draw(graphic)
    text = "WhoBoom"
    font = _font(92)
    bbox = draw.textbbox((0, 0), text, font=font)
    text_w = bbox[2] - bbox[0]
    text_h = bbox[3] - bbox[1]
    text_x = icon_x + 300 + 56
    max_right = 1024 - 48
    if text_x + text_w > max_right:
        font = _font(72)
        bbox = draw.textbbox((0, 0), text, font=font)
        text_w = bbox[2] - bbox[0]
        text_h = bbox[3] - bbox[1]
    text_y = (500 - text_h) // 2 - bbox[1]
    draw.text((text_x, text_y), text, font=font, fill=(255, 255, 255))
    _save(graphic, branding / "feature_graphic.png")


def _write_ios() -> None:
    iconset = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    contents_path = iconset / "Contents.json"
    if not contents_path.is_file():
        return
    contents = json.loads(contents_path.read_text(encoding="utf-8"))
    for entry in contents.get("images", []):
        filename = entry.get("filename")
        size_text = entry.get("size", "")
        scale_text = entry.get("scale", "1x")
        if not filename or "x" not in size_text:
            continue
        logical = float(size_text.split("x", 1)[0])
        scale = float(scale_text.replace("x", "") or "1")
        pixels = max(1, int(round(logical * scale)))
        image = _flatten(_render(pixels, rounded=False, mark_only=False, safe=False))
        _save(image, iconset / filename)


def main() -> None:
    _write_android()
    _write_splash_xml()
    _write_store()
    _write_ios()
    print("WhoBoom markası yazıldı.")


if __name__ == "__main__":
    main()
