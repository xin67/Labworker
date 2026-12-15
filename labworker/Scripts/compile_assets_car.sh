#!/bin/bash
set -euo pipefail

# 使用完整版 Xcode 的 actool 将深/浅色 1024px 图标编译为原生 macOS Assets.car
# 默认输出路径：labworker/Resources/Precompiled/Assets.car
# 可在 GitHub Actions macOS Runner（workflow_dispatch）或安装了完整版 Xcode 的本机运行。

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
RESOURCES_DIR="$DIR/Sources/CloneStudioCore/Resources"
LIGHT_SRC="$RESOURCES_DIR/AppIcon_Light_1024.png"
DARK_SRC="$RESOURCES_DIR/AppIcon_Dark_1024.png"
OUTPUT_CAR="${1:-$DIR/Resources/Precompiled/Assets.car}"

if ! xcrun --find actool >/dev/null 2>&1; then
    echo "❌ 未检测到 Xcode actool（仅安装 Command Line Tools 无法编译 Assets.car）。" >&2
    echo "   请在 GitHub Actions 中手动触发 'Compile Precompiled Assets.car' 工作流，或在安装了完整版 Xcode 的机器上执行本脚本。" >&2
    exit 1
fi

if [ ! -f "$LIGHT_SRC" ] || [ ! -f "$DARK_SRC" ]; then
    echo "❌ 缺少源图标文件：" >&2
    echo "   Light: $LIGHT_SRC" >&2
    echo "   Dark:  $DARK_SRC" >&2
    exit 1
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/labworker-assets-car.XXXXXX")"
cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

XCASSETS_DIR="$TMP_DIR/AppIcon.xcassets"
ICONSET_DIR="$XCASSETS_DIR/AppIcon.appiconset"
COMPILE_OUT_DIR="$TMP_DIR/out"
mkdir -p "$ICONSET_DIR" "$COMPILE_OUT_DIR"

echo "🎨 Generating macOS AppIcon.appiconset (Any/Light + Dark)..."
for px in 16 32 64 128 256 512 1024; do
    sips -z "$px" "$px" "$LIGHT_SRC" --out "$ICONSET_DIR/AppIcon_Light_${px}.png" >/dev/null
    sips -z "$px" "$px" "$DARK_SRC" --out "$ICONSET_DIR/AppIcon_Dark_${px}.png" >/dev/null
done

cat <<'EOF' > "$XCASSETS_DIR/Contents.json"
{
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF

cat <<'EOF' > "$ICONSET_DIR/Contents.json"
{
  "images" : [
    {
      "filename" : "AppIcon_Light_16.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "16x16"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_16.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "16x16"
    },
    {
      "filename" : "AppIcon_Light_32.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "16x16"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_32.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "16x16"
    },
    {
      "filename" : "AppIcon_Light_32.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "32x32"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_32.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "32x32"
    },
    {
      "filename" : "AppIcon_Light_64.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "32x32"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_64.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "32x32"
    },
    {
      "filename" : "AppIcon_Light_128.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "128x128"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_128.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "128x128"
    },
    {
      "filename" : "AppIcon_Light_256.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "128x128"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_256.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "128x128"
    },
    {
      "filename" : "AppIcon_Light_256.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "256x256"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_256.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "256x256"
    },
    {
      "filename" : "AppIcon_Light_512.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "256x256"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_512.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "256x256"
    },
    {
      "filename" : "AppIcon_Light_512.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "512x512"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_512.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "512x512"
    },
    {
      "filename" : "AppIcon_Light_1024.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "512x512"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "AppIcon_Dark_1024.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "512x512"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF

echo "🔨 Compiling Assets.car via xcrun actool..."
xcrun actool \
    --compile "$COMPILE_OUT_DIR" \
    --platform macosx \
    --minimum-deployment-target 14.0 \
    --app-icon AppIcon \
    --output-partial-info-plist "$TMP_DIR/partial-info.plist" \
    "$XCASSETS_DIR"

if [ ! -s "$COMPILE_OUT_DIR/Assets.car" ]; then
    echo "❌ actool 未生成有效的 Assets.car。" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUTPUT_CAR")"
cp -f "$COMPILE_OUT_DIR/Assets.car" "$OUTPUT_CAR"

CAR_SIZE="$(wc -c < "$OUTPUT_CAR" | tr -d ' ')"
echo "✅ Compiled Assets.car -> $OUTPUT_CAR (${CAR_SIZE} bytes)"

if xcrun --find assetutil >/dev/null 2>&1; then
    echo "🔍 Verifying compiled Asset Catalog renditions:"
    xcrun assetutil --info "$OUTPUT_CAR" | head -n 40 || true
fi
