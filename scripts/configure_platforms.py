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
    if "KomaPressWidgetProvider" not in txt:
        receiver = '''        <receiver
            android:name=".KomaPressWidgetProvider"
            android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data
                android:name="android.appwidget.provider"
                android:resource="@xml/komapress_widget_info" />
        </receiver>
    </application>'''
        txt = txt.replace("</application>", receiver, 1)
    MANIFEST.write_text(txt, encoding="utf-8")


def generate_android_widget():
    kt_dir = ROOT / "android" / "app" / "src" / "main" / "kotlin" / "com" / "angelvisionlabs" / "komapress"
    kt_dir.mkdir(parents=True, exist_ok=True)
    (kt_dir / "KomaPressWidgetProvider.kt").write_text('''package com.angelvisionlabs.komapress

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class KomaPressWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val title = prefs.getString("flutter.kp_widget_title", "KomaPress") ?: "KomaPress"
        val progress = prefs.getString("flutter.kp_widget_progress", "Tap to resume reading") ?: "Tap to resume reading"

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.komapress_widget)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_progress, progress)
            val intent = Intent(context, MainActivity::class.java)
            val pending = PendingIntent.getActivity(
                context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
''', encoding="utf-8")

    layout_dir = RES_DIR / "layout"
    layout_dir.mkdir(parents=True, exist_ok=True)
    (layout_dir / "komapress_widget.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="#F4F1EA"
    android:orientation="vertical"
    android:padding="14dp">

    <TextView
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:text="KOMAPRESS"
        android:textColor="#66645F"
        android:textSize="10sp"
        android:textStyle="bold" />

    <TextView
        android:id="@+id/widget_title"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="4dp"
        android:ellipsize="end"
        android:maxLines="1"
        android:text="KomaPress"
        android:textColor="#161615"
        android:textSize="15sp"
        android:textStyle="bold" />

    <TextView
        android:id="@+id/widget_progress"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="2dp"
        android:text="Tap to resume reading"
        android:textColor="#444340"
        android:textSize="12sp" />
</LinearLayout>
''', encoding="utf-8")

    xml_dir = RES_DIR / "xml"
    xml_dir.mkdir(parents=True, exist_ok=True)
    (xml_dir / "komapress_widget_info.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:initialLayout="@layout/komapress_widget"
    android:minWidth="180dp"
    android:minHeight="64dp"
    android:resizeMode="horizontal|vertical"
    android:targetCellWidth="3"
    android:targetCellHeight="1"
    android:updatePeriodMillis="1800000"
    android:widgetCategory="home_screen" />
''', encoding="utf-8")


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


if __name__ == "__main__":
    patch_manifest()
    generate_android_widget()
    generate_mipmaps()
    print("Configured AndroidManifest.xml, home screen widget, and E-Ink Paper mipmap icons.")
