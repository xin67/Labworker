#!/bin/bash
set -euo pipefail

# 使用 Xcode 26+ 的 actool 将 Labworker 浅色/深色原生图层编译为支持 macOS 26/27 Liquid Glass
# 动态外观切换（Light / Dark / Tinted）与 macOS 14/15 兼容回退的 Assets.car。
# 默认输出路径：labworker/Resources/Precompiled/Assets.car
# 可在 GitHub Actions macos-26 Runner（workflow_dispatch）或安装了 Xcode 26+ 的本机运行。

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
OUTPUT_CAR="${1:-$DIR/Resources/Precompiled/Assets.car}"

if ! xcrun --find actool >/dev/null 2>&1; then
    echo "❌ 未检测到 Xcode actool（仅安装 Command Line Tools 无法编译 Assets.car）。" >&2
    echo "   请在 GitHub Actions 中手动触发 'Compile Precompiled Assets.car'（macos-26）工作流，或在安装了 Xcode 26+ 的机器上执行本脚本。" >&2
    exit 1
fi

XCODE_MAJOR="$(xcodebuild -version 2>/dev/null | awk '/^Xcode / { split($2, v, "."); print v[1]; exit }' || true)"
if [ -n "$XCODE_MAJOR" ] && [ "$XCODE_MAJOR" -lt 26 ]; then
    echo "❌ 当前 Xcode 主版本为 ${XCODE_MAJOR}；编译支持 macOS 原生深浅色动态切换的 .icon (IconImageStack) 需要 Xcode 26+。" >&2
    echo "   请在 GitHub Actions 'Compile Precompiled Assets.car'（runs-on: macos-26）中运行本脚本。" >&2
    exit 1
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/labworker-assets-car.XXXXXX")"
cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

ICON_BUNDLE_DIR="$TMP_DIR/AppIcon.icon"
ASSETS_DIR="$ICON_BUNDLE_DIR/Assets"
COMPILE_OUT_DIR="$TMP_DIR/out"
RENDER_SWIFT="$TMP_DIR/render_icon_layers.swift"
mkdir -p "$ASSETS_DIR" "$COMPILE_OUT_DIR"

echo "🎨 Rendering transparent 1024x1024 Light & Dark plasmid layers for Icon Composer (.icon)..."
cat <<'SWIFT_EOF' > "$RENDER_SWIFT"
import Cocoa
import CoreGraphics

func makeBitmapContext(pixelSize: Int) -> (NSBitmapImageRep, CGContext)? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }
    rep.size = NSSize(width: pixelSize, height: pixelSize)
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    return (rep, nsCtx.cgContext)
}

func savePNG(_ rep: NSBitmapImageRep, to path: String) {
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to encode PNG: \(path)\n", stderr)
        exit(1)
    }
    do {
        try data.write(to: URL(fileURLWithPath: path))
    } catch {
        fputs("Failed to write PNG \(path): \(error)\n", stderr)
        exit(1)
    }
}

// Preserve exact Labworker proportions from generate_icon.py (824x824 squircle inside 1024x1024)
// mapped cleanly onto Icon Composer's full-bleed 1024x1024 canvas (scale factor = 1024 / 824).
let canvasScale: CGFloat = 1024.0 / 824.0

func renderAmbientLayer(pixelSize: Int, isLight: Bool) -> NSBitmapImageRep? {
    guard let (rep, ctx) = makeBitmapContext(pixelSize: pixelSize) else { return nil }
    let size = CGFloat(pixelSize)
    let cx = size * 0.5
    let cy = size * 0.5
    let colorSpace = CGColorSpaceCreateDeviceRGB()

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // 1. Soft radial ambient glow in center
    let glowCenter = isLight
        ? CGColor(srgbRed: 0.14, green: 0.58, blue: 0.96, alpha: 0.12)
        : CGColor(srgbRed: 0.18, green: 0.72, blue: 0.98, alpha: 0.24)
    let glowEdge = CGColor(srgbRed: 0.14, green: 0.58, blue: 0.96, alpha: 0.0)
    if let radGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [glowCenter, glowEdge] as CFArray,
        locations: [0.0, 1.0]
    ) {
        ctx.drawRadialGradient(
            radGrad,
            startCenter: CGPoint(x: cx, y: cy),
            startRadius: 0,
            endCenter: CGPoint(x: cx, y: cy),
            endRadius: size * 0.34 * canvasScale,
            options: []
        )
    }

    // 2. Subtle circular guide ring track
    let ringRadius = size * 0.245 * canvasScale
    ctx.saveGState()
    ctx.addArc(center: CGPoint(x: cx, y: cy), radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.setLineWidth(size * 0.014 * canvasScale)
    ctx.setStrokeColor(
        isLight
            ? CGColor(srgbRed: 0.15, green: 0.35, blue: 0.72, alpha: 0.11)
            : CGColor(srgbRed: 0.58, green: 0.78, blue: 1.00, alpha: 0.14)
    )
    ctx.strokePath()
    ctx.restoreGState()

    return rep
}

func renderPlasmidLayer(pixelSize: Int, isLight: Bool) -> NSBitmapImageRep? {
    guard let (rep, ctx) = makeBitmapContext(pixelSize: pixelSize) else { return nil }
    let size = CGFloat(pixelSize)
    let cx = size * 0.5
    let cy = size * 0.5
    let colorSpace = CGColorSpaceCreateDeviceRGB()

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let ringRadius = size * 0.245 * canvasScale
    let ringWidth = size * 0.074 * canvasScale

    // Crisp unshadowed gradient arcs so Icon Composer applies native Liquid Glass specular rim & shadow cleanly.
    func drawGradientArc(startDeg: CGFloat, endDeg: CGFloat, c1: CGColor, c2: CGColor) {
        let sRad = startDeg * .pi / 180.0
        let eRad = endDeg * .pi / 180.0

        ctx.saveGState()
        ctx.addArc(center: CGPoint(x: cx, y: cy), radius: ringRadius, startAngle: sRad, endAngle: eRad, clockwise: false)
        ctx.setLineWidth(ringWidth)
        ctx.setLineCap(.round)
        ctx.replacePathWithStrokedPath()
        ctx.clip()

        let pStart = CGPoint(x: cx + ringRadius * cos(sRad), y: cy + ringRadius * sin(sRad))
        let pEnd = CGPoint(x: cx + ringRadius * cos(eRad), y: cy + ringRadius * sin(eRad))
        if let arcGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [c1, c2] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                arcGrad,
                start: pStart,
                end: pEnd,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()
    }

    // Vector Backbone Arc (108° -> 342° CCW)
    let backboneC1 = isLight
        ? CGColor(srgbRed: 0.11, green: 0.39, blue: 0.95, alpha: 1.0)
        : CGColor(srgbRed: 0.22, green: 0.52, blue: 0.98, alpha: 1.0)
    let backboneC2 = isLight
        ? CGColor(srgbRed: 0.05, green: 0.65, blue: 0.91, alpha: 1.0)
        : CGColor(srgbRed: 0.22, green: 0.78, blue: 0.98, alpha: 1.0)
    drawGradientArc(startDeg: 108, endDeg: 342, c1: backboneC1, c2: backboneC2)

    // Recombinant Insert Arc (12° -> 78° CCW)
    let insertC1 = isLight
        ? CGColor(srgbRed: 0.06, green: 0.73, blue: 0.51, alpha: 1.0)
        : CGColor(srgbRed: 0.20, green: 0.85, blue: 0.62, alpha: 1.0)
    let insertC2 = isLight
        ? CGColor(srgbRed: 0.02, green: 0.59, blue: 0.41, alpha: 1.0)
        : CGColor(srgbRed: 0.06, green: 0.72, blue: 0.50, alpha: 1.0)
    drawGradientArc(startDeg: 12, endDeg: 78, c1: insertC1, c2: insertC2)

    // Two Homology Junction Dots (-3° and +93°)
    let dotRadius = size * 0.015 * canvasScale
    for deg in [-3.0, 93.0] {
        let rad = CGFloat(deg * .pi / 180.0)
        let dx = cx + ringRadius * cos(rad)
        let dy = cy + ringRadius * sin(rad)
        let dotRect = CGRect(x: dx - dotRadius, y: dy - dotRadius, width: dotRadius * 2, height: dotRadius * 2)
        ctx.saveGState()
        ctx.setFillColor(
            isLight
                ? CGColor(srgbRed: 0.08, green: 0.62, blue: 0.88, alpha: 0.95)
                : CGColor(srgbRed: 0.35, green: 0.85, blue: 0.98, alpha: 0.95)
        )
        ctx.fillEllipse(in: dotRect)
        ctx.restoreGState()
    }

    return rep
}

let outDir = CommandLine.arguments[1]
if let img = renderPlasmidLayer(pixelSize: 1024, isLight: true) {
    savePNG(img, to: "\(outDir)/Plasmid_Light.png")
}
if let img = renderPlasmidLayer(pixelSize: 1024, isLight: false) {
    savePNG(img, to: "\(outDir)/Plasmid_Dark.png")
}
if let img = renderAmbientLayer(pixelSize: 1024, isLight: true) {
    savePNG(img, to: "\(outDir)/Ambient_Light.png")
}
if let img = renderAmbientLayer(pixelSize: 1024, isLight: false) {
    savePNG(img, to: "\(outDir)/Ambient_Dark.png")
}
SWIFT_EOF

/usr/bin/swift "$RENDER_SWIFT" "$ASSETS_DIR"

cat <<'JSON_EOF' > "$ICON_BUNDLE_DIR/icon.json"
{
  "fill-specializations" : [
    {
      "value" : {
        "linear-gradient" : [
          "srgb:0.99500,0.99800,1.00000,1.00000",
          "srgb:0.89800,0.93500,0.98500,1.00000"
        ]
      }
    },
    {
      "appearance" : "dark",
      "value" : {
        "linear-gradient" : [
          "srgb:0.10500,0.14800,0.24500,1.00000",
          "srgb:0.04500,0.06500,0.12200,1.00000"
        ]
      }
    }
  ],
  "groups" : [
    {
      "layers" : [
        {
          "glass" : true,
          "hidden-specializations" : [
            {
              "value" : false
            },
            {
              "appearance" : "dark",
              "value" : true
            }
          ],
          "image-name" : "Plasmid_Light.png",
          "name" : "PlasmidLight"
        },
        {
          "glass" : true,
          "hidden-specializations" : [
            {
              "value" : true
            },
            {
              "appearance" : "dark",
              "value" : false
            },
            {
              "appearance" : "tinted",
              "value" : true
            }
          ],
          "image-name" : "Plasmid_Dark.png",
          "name" : "PlasmidDark"
        }
      ],
      "lighting" : "individual",
      "name" : "Plasmid",
      "shadow-specializations" : [
        {
          "value" : {
            "kind" : "neutral",
            "opacity" : 0.25
          }
        },
        {
          "appearance" : "dark",
          "value" : {
            "kind" : "neutral",
            "opacity" : 0.5
          }
        }
      ],
      "specular" : true,
      "translucency" : {
        "enabled" : true,
        "value" : 0.25
      }
    },
    {
      "layers" : [
        {
          "glass" : false,
          "hidden-specializations" : [
            {
              "value" : false
            },
            {
              "appearance" : "dark",
              "value" : true
            },
            {
              "appearance" : "tinted",
              "value" : true
            }
          ],
          "image-name" : "Ambient_Light.png",
          "name" : "AmbientLight"
        },
        {
          "glass" : false,
          "hidden-specializations" : [
            {
              "value" : true
            },
            {
              "appearance" : "dark",
              "value" : false
            },
            {
              "appearance" : "tinted",
              "value" : true
            }
          ],
          "image-name" : "Ambient_Dark.png",
          "name" : "AmbientDark"
        }
      ],
      "name" : "AmbientGuide",
      "shadow" : {
        "kind" : "none",
        "opacity" : 0
      },
      "specular" : false
    }
  ],
  "supported-platforms" : {
    "circles" : [
      "watchOS"
    ],
    "squares" : "shared"
  }
}
JSON_EOF

echo "🔨 Compiling AppIcon.icon -> Assets.car via Xcode 26+ xcrun actool..."
xcrun actool \
    --compile "$COMPILE_OUT_DIR" \
    --platform macosx \
    --minimum-deployment-target 14.0 \
    --target-device mac \
    --app-icon AppIcon \
    --output-partial-info-plist "$TMP_DIR/partial-info.plist" \
    --output-format human-readable-text \
    --notices --warnings --errors \
    "$ICON_BUNDLE_DIR" \
    </dev/null

if [ ! -s "$COMPILE_OUT_DIR/Assets.car" ]; then
    echo "❌ actool 未生成有效的 Assets.car。" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUTPUT_CAR")"
cp -f "$COMPILE_OUT_DIR/Assets.car" "$OUTPUT_CAR"

CAR_SIZE="$(wc -c < "$OUTPUT_CAR" | tr -d ' ')"
echo "✅ Compiled Assets.car -> $OUTPUT_CAR (${CAR_SIZE} bytes)"

echo "🔍 Verifying Light + Dark native IconImageStack renditions via assetutil..."
/usr/bin/python3 - "$OUTPUT_CAR" <<'PYEOF'
import json
import subprocess
import sys

car_path = sys.argv[1]
data = json.loads(subprocess.check_output(["xcrun", "assetutil", "--info", car_path]))
header = data[0] if data else {}
appearances = header.get("Appearances", {})
stacks = [x for x in data[1:] if x.get("AssetType") == "IconImageStack" and x.get("Name") == "AppIcon"]
stack_appearances = sorted({x.get("Appearance") for x in stacks if x.get("Appearance")})
fallback_icons = [x for x in data[1:] if x.get("AssetType") == "Icon Image" and x.get("Name") == "AppIcon"]

print(f"   AssetStorageVersion: {header.get('AssetStorageVersion')}")
print(f"   Platform: {header.get('Platform')} {header.get('PlatformVersion')}")
print(f"   Header Appearances: {sorted(appearances.keys())}")
print(f"   IconImageStack Appearances: {stack_appearances}")
print(f"   Fallback Icon Image count: {len(fallback_icons)}")

required = {"NSAppearanceNameAqua", "NSAppearanceNameDarkAqua"}
missing = sorted(required - set(stack_appearances))
if missing:
    print(f"❌ Assets.car 缺少原生动态外观变体: {missing}", file=sys.stderr)
    sys.exit(1)

print("✅ Verified native Light + Dark IconImageStack renditions in Assets.car!")
PYEOF
