#!/usr/bin/env python3
import os
import re
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
RES_DIR = ROOT / "android" / "app" / "src" / "main" / "res"


def patch_manifest():
    if not MANIFEST.exists():
        return
    txt = MANIFEST.read_text(encoding="utf-8")
    if "android.permission.INTERNET" not in txt:
        txt = txt.replace(
            "<manifest ",
            '<manifest ',
            1,
        )
        txt = txt.replace(
            "<application",
            '    <uses-permission android:name="android.permission.INTERNET"/>\n    <application',
            1,
        )
    txt = re.sub(r'android:label="[^"]*"', 'android:label="KomaPress"', txt)
    if "usesCleartextTraffic" not in txt:
        txt = txt.replace("<application", '<application android:usesCleartextTraffic="true"', 1)
    MANIFEST.write_text(txt, encoding="utf-8")


def generate_eink_icon(size: int) -> Image.Image:
    paper = (244, 241, 234, 255)
    bright = (250, 248, 243, 255)
    ink = (22, 22, 21, 255)

    img = Image.new("RGBA", (size, size), paper)
    d = ImageDraw.Draw(img)

    pad = max(2, size // 12)
    # Outer crisp ink frame
    d.rectangle([pad, pad, size - pad - 1, size - pad - 1], outline=ink, width=max(2, size // 28))

    # Book shape in center
    bx1 = int(size * 0.24)
    by1 = int(size * 0.22)
    bx2 = int(size * 0.76)
    by2 = int(size * 0.78)
    spine = int(size * 0.33)
    d.rectangle([bx1, by1, bx2, by2], fill=bright, outline=ink, width=max(2, size // 24))
    d.rectangle([bx1, by1, spine, by2], fill=ink)

    # Bookmark ribbon
    rx1 = int(size * 0.56)
    rx2 = int(size * 0.64)
    d.rectangle([rx1, by1, rx2, int(size * 0.44)], fill=ink)
    return img


def generate_mipmaps():
    sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, px in sizes.items():
        out_dir = RES_DIR / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        icon = generate_eink_icon(px)
        icon.save(out_dir / "ic_launcher.png")


def patch_gradle_compile_sdk():
    root_gradle = ROOT / "android" / "build.gradle.kts"
    if root_gradle.exists():
        txt = root_gradle.read_text(encoding="utf-8")
        snippet = """
subprojects {
    afterEvaluate {
        if (plugins.hasPlugin("com.android.library")) {
            extensions.findByName("android")?.let { ext ->
                try {
                    val m = ext.javaClass.getMethod("setCompileSdk", Int::class.javaPrimitiveType)
                    m.invoke(ext, 36)
                } catch (_: Exception) {}
            }
        }
    }
}
"""
        if "setCompileSdk" not in txt:
            root_gradle.write_text(txt + "\n" + snippet, encoding="utf-8")


if __name__ == "__main__":
    patch_manifest()
    patch_gradle_compile_sdk()
    generate_mipmaps()
    print("Configured AndroidManifest.xml, Gradle compileSdk, and generated E-Ink Paper mipmap icons.")
