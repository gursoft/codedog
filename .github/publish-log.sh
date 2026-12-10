#!/usr/bin/env bash
# CI çıktılarını (log, apk) ci-logs dalına ayrı bir klonda yayınlar; çalışma klasörüne dokunmaz.
# Kullanım: .github/publish-log.sh "mesaj" dosya1 [dosya2 ...]
set -u
MSG="$1"; shift
D="$RUNNER_TEMP/ci-logs-repo"
URL="https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
for i in 1 2 3; do
  rm -rf "$D"
  if ! git clone -q --depth 1 -b ci-logs "$URL" "$D" 2>/dev/null; then
    git init -q "$D" && git -C "$D" checkout -q -b ci-logs && git -C "$D" remote add origin "$URL"
  fi
  git -C "$D" rm -rfq . >/dev/null 2>&1 || true
  for f in "$@"; do [ -f "$f" ] && cp "$f" "$D/"; done
  git -C "$D" add -A
  git -C "$D" -c user.name=ci -c user.email=ci@users.noreply.github.com commit -qm "$MSG" || exit 0
  git -C "$D" push -q origin ci-logs && exit 0
  sleep 10
done
exit 0
