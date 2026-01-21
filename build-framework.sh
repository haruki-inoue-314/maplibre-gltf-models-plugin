#!/bin/bash
set -e

echo "Starting MapLibreGLTFPlugin framework build..."

# 1. MapLibre 6.22.1のxcframeworkをプラグインプロジェクトにコピー
echo "[1/5] Copying MapLibre.xcframework..."
\cp -Rf /Users/haruki.inoue/src/workhubApp-iOS-Experience/WorkhubKit/.build/artifacts/maplibre-gl-native-distribution/MapLibre/MapLibre.xcframework \
  /Users/haruki.inoue/src/maplibre-gltf-models-plugin/MLGLTFPlugin/MLGLTFPlugin/Frameworks/

# 2. プラグインをビルド（iOS device）
echo "[2/5] Building plugin for iOS device..."
cd /Users/haruki.inoue/src/maplibre-gltf-models-plugin/MLGLTFPlugin
xcodebuild archive -scheme MapLibreGLTFPlugin -destination "generic/platform=iOS" \
  -archivePath ~/Desktop/gltf-build/ios.xcarchive \
  SKIP_INSTALL=NO BUILD_LIBRARY_FOR_DISTRIBUTION=YES \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO

# 3. プラグインをビルド（iOS Simulator）
echo "[3/5] Building plugin for iOS Simulator..."
xcodebuild archive -scheme MapLibreGLTFPlugin -destination "generic/platform=iOS Simulator" \
  -archivePath ~/Desktop/gltf-build/simulator.xcarchive \
  SKIP_INSTALL=NO BUILD_LIBRARY_FOR_DISTRIBUTION=YES \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO

# 4. 既存のxcframeworkを削除してから新規作成
echo "[4/5] Creating xcframework..."
rm -rf ~/Desktop/gltf-build/MapLibreGLTFPlugin.xcframework
xcodebuild -create-xcframework \
  -framework ~/Desktop/gltf-build/ios.xcarchive/Products/Library/Frameworks/MapLibreGLTFPlugin.framework \
  -framework ~/Desktop/gltf-build/simulator.xcarchive/Products/Library/Frameworks/MapLibreGLTFPlugin.framework \
  -output ~/Desktop/gltf-build/MapLibreGLTFPlugin.xcframework

# 5. WorkhubKitにコピー
echo "[5/5] Copying framework to WorkhubKit..."
\cp -Rf ~/Desktop/gltf-build/MapLibreGLTFPlugin.xcframework \
  /Users/haruki.inoue/src/workhubApp-iOS-Experience/WorkhubKit/Frameworks/

echo "✅ Framework build and deployment completed successfully!"
