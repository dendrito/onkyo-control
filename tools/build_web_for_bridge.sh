#!/usr/bin/env bash
# Builds the webapp fully self-contained (works without internet) for the
# computer bridge in bridge/.
set -euo pipefail
cd "$(dirname "$0")/../app"
flutter build web --release --no-web-resources-cdn
echo "Built app/build/web. Run: cd bridge && dart run bin/bridge.dart"
