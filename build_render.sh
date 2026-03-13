#!/usr/bin/env bash
# Render.com build script for Flutter Web App

set -e

echo "🔧 Installing Flutter..."
git clone https://github.com/flutter/flutter.git --depth 1 -b stable /opt/flutter
export PATH="$PATH:/opt/flutter/bin"

echo "✅ Verifying Flutter..."
flutter doctor --android-licenses || true

echo "📦 Getting dependencies..."
flutter pub get

echo "🏗️ Building Flutter Web App..."
# Passing the API key securely from Render Environment Variables
flutter build web --release --base-href "/" --dart-define=GEMMA_API_KEY=$GEMMA_API_KEY

echo "✅ Build complete! Artifacts in build/web"
