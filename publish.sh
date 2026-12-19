#!/usr/bin/env bash
# gh にログイン済みなら、公開リポジトリ kkgkkei/int を作って（なければ）push し、
# GitHub Pages（main / ルート）を有効にして公開URLを表示する。ログインはしない。
set -euo pipefail
cd "$(dirname "$0")"
REPO_NAME="${REPO_NAME:-int}"
command -v gh >/dev/null 2>&1 || { echo "gh が見つかりません。" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "GitHub にログインしていません。" >&2; exit 1; }
OWNER="$(gh api user --jq .login)"
FULL="$OWNER/$REPO_NAME"
git rev-parse --is-inside-work-tree >/dev/null
git branch -M main
gh auth setup-git >/dev/null 2>&1 || true
if gh repo view "$FULL" >/dev/null 2>&1; then
  git remote get-url origin >/dev/null 2>&1 && git remote set-url origin "https://github.com/$FULL.git" || git remote add origin "https://github.com/$FULL.git"
  git push -u origin main
else
  gh repo create "$REPO_NAME" --public --source . --remote origin --push
fi
if gh api "repos/$FULL/pages" >/dev/null 2>&1; then
  gh api -X PUT "repos/$FULL/pages" -f "source[branch]=main" -f "source[path]=/" >/dev/null
else
  gh api -X POST "repos/$FULL/pages" -f "source[branch]=main" -f "source[path]=/" >/dev/null
fi
echo "公開URL: https://$OWNER.github.io/$REPO_NAME/"
