#!/usr/bin/env bash
# Кладёт результаты прогона (статус, ошибки, скриншоты, видео, IPA) в ветку ci-results,
# чтобы их можно было забрать обычным git без доступа к интерфейсу GitHub.
set -uo pipefail

mkdir -p ci-out
SHORT_SHA="${GITHUB_SHA:0:7}"
# Основная ветка → ci-results; остальные (параллельные доработки) → ci-results-<ветка>.
REF_NAME="${GITHUB_REF_NAME:-}"
if [ -z "$REF_NAME" ] || [ "$REF_NAME" = "claude/fitness-app" ]; then
  RESULTS_BRANCH="ci-results"
else
  RESULTS_BRANCH="ci-results-${REF_NAME//\//-}"
fi
{
  echo "commit: ${SHORT_SHA}"
  echo "branch: ${REF_NAME}"
  echo "status: ${JOB_STATUS:-unknown}"
  echo "date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "run: ${GITHUB_SERVER_URL:-}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}"
  echo "simulator: ${SIM_NAME:-?} iOS ${SIM_OS:-?}"
  head -n 2 ci-out/xcode.txt 2>/dev/null || true
} > ci-out/summary.txt

for log in logs/*.log; do
  [ -f "$log" ] || continue
  tail -n 200 "$log" > "ci-out/tail-$(basename "$log")"
done

cd ci-out
rm -rf .git
git init -q
git checkout -q -b "$RESULTS_BRANCH"
git add -A
git -c user.name="forma-ci" -c user.email="forma-ci@users.noreply.github.com" commit -qm "CI ${SHORT_SHA}: ${JOB_STATUS:-unknown}"
git push -q -f "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "$RESULTS_BRANCH"
echo "Результаты опубликованы в ветку $RESULTS_BRANCH"
