#!/usr/bin/env bash
set -euo pipefail

# В push используется существующая авторизация actions/checkout.
mkdir -p build
results=$(mktemp -d "$PWD/build/results.XXXXXX")
git worktree add --detach "$results" HEAD
trap 'git worktree remove --force "$results"' EXIT
git -C "$results" switch --orphan ci-results
cp -R ci-out/. "$results/"
git -C "$results" add -A
git -C "$results" -c user.name=yasno-ci -c user.email=yasno-ci@users.noreply.github.com \
    commit -qm "Сборка ${GITHUB_SHA:0:7}, ${JOB_STATUS}"
git -C "$results" push --force origin HEAD:refs/heads/ci-results
