#!/usr/bin/env bash
# Flutter uygulamasının tarayıcı sürümünü derler ve GitHub Pages'te
# yayınlanan uygulama/ klasörüne kopyalar.
# Kullanım: bash scripts/web-derle.sh
set -euo pipefail
kok="$(cd "$(dirname "$0")/.." && pwd)"
cd "$kok/mobil"
flutter build web --release --base-href /karbon-ayak-izi/uygulama/
rm -rf "$kok/uygulama"
cp -r build/web "$kok/uygulama"
# Grafik motoru (CanvasKit) çalışırken Google'ın sunucusundan yüklenir; depoda tutulmaz.
rm -rf "$kok/uygulama/canvaskit"
echo "uygulama/ güncellendi"
