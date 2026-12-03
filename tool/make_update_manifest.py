#!/usr/bin/env python3
"""Собирает update.json для GitHub Release.

Запускается из GitHub Actions после сборки APK. Все значения берутся из
переменных окружения, чтобы не хранить версию в двух местах.
"""

from __future__ import annotations

import json
import os
from datetime import datetime, timezone
from pathlib import Path


def required(name: str) -> str:
    value = os.environ.get(name, "").strip()
    if not value:
        raise SystemExit(f"Не задана переменная окружения {name}")
    return value


def main() -> None:
    version = required("VERSION")
    version_code = int(required("VERSION_CODE"))
    tag = required("TAG")
    repository = required("GITHUB_REPOSITORY")
    sha256 = required("SHA256")
    size_bytes = int(required("SIZE"))
    changelog = os.environ.get("CHANGELOG", "").strip() or "Автоматическая сборка."
    min_supported = int(os.environ.get("MIN_SUPPORTED_VERSION_CODE", "100"))
    channel = "beta" if os.environ.get("PRERELEASE", "").lower() == "true" else "stable"

    apk_asset = f"geopolitica-{version}.apk"
    apk_url = (
        f"https://github.com/{repository}/releases/download/{tag}/{apk_asset}"
    )

    manifest = {
        "versionCode": version_code,
        "versionName": version,
        "channel": channel,
        "apkAsset": apk_asset,
        "apkUrl": apk_url,
        "sha256": sha256.lower(),
        "sizeBytes": size_bytes,
        "minSupportedVersionCode": min_supported,
        "force": False,
        "rolloutPercent": 100,
        "changelog": changelog,
        "publishedAt": datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z"),
    }

    output = Path("release/update.json")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(output.read_text(encoding="utf-8"))


if __name__ == "__main__":
    main()
