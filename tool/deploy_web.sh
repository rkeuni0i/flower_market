#!/usr/bin/env bash
# 웹앱을 빌드해 GitHub Pages(gh-pages 브랜치)에 올린다: bash tool/deploy_web.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1 # Git Bash가 --base-href를 윈도우 경로로 바꾸지 않게 한다.

# 카카오맵 키는 깃에 올리지 않는 kakao_key.txt에서 읽는다. 없으면 OpenStreetMap을 쓴다.
key=$(tr -d '[:space:]' < kakao_key.txt 2>/dev/null || true)
# 카카오톡 공유는 oddbud 앱의 JavaScript 키를 쓴다. 없으면 공유 창만 쓴다.
share=$(tr -d '[:space:]' < kakao_share_key.txt 2>/dev/null || true)
flutter build web --release --no-web-resources-cdn --base-href /flower_market/ \
  --dart-define=KAKAO_JS_KEY="$key" --dart-define=KAKAO_SHARE_KEY="$share"
rm -f build/web/canvaskit/*.symbols build/web/canvaskit/*/*.symbols
touch build/web/.nojekyll

remote=$(git remote get-url origin)
name=$(git config user.name)
email=$(git config user.email)
source=$(git rev-parse --short HEAD)
cd build/web
rm -rf .git
git init -q -b gh-pages
git config core.autocrlf false
git add -A
git -c user.name="$name" -c user.email="$email" commit -q -m "웹앱 배포 ($source)"
# 이 브랜치는 빌드 결과만 담으므로 기록을 쌓지 않고 덮어쓴다.
git push -q --force "$remote" gh-pages
rm -rf .git
echo "올렸습니다: https://rkeuni0i.github.io/flower_market/"
