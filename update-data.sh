#!/usr/bin/env bash
# 定期更新用: data/items.json と images/ を検証し、変更があれば commit して push する。
# アイテムの追加・編集は data/items.json を直接編集し、画像を images/<ASIN>.jpg に置く。
# 使い方: ./update-data.sh [コミットメッセージ]
set -euo pipefail
cd "$(dirname "$0")"

python3 - <<'PY'
import json, os, re, sys
from PIL import Image
d = json.load(open("data/items.json"))
tag = d.get("amazon_tag", "")
errs = []
if tag != "sohganizer-22": errs.append(f"amazon_tag が想定外: {tag}")
seen = set()
for it in d["items"]:
    a = it.get("asin", "")
    if not re.fullmatch(r"[A-Z0-9]{10}", a): errs.append(f"ASIN の形式が不正: {a}")
    if a in seen: errs.append(f"ASIN が重複: {a}")
    seen.add(a)
    img = it.get("image", "")
    if not os.path.isfile(img) or os.path.getsize(img) == 0: errs.append(f"画像がありません: {a} {img}")
    else:
        try: Image.open(img).verify()
        except Exception as e: errs.append(f"画像を開けません: {a} {e}")
    for k in ("category", "name", "brand"):
        if not it.get(k): errs.append(f"{k} が空: {a}")
if errs:
    print("\n".join(errs), file=sys.stderr); sys.exit(1)
print(f"OK: {len(d['items'])} items")
PY

git add -A
if git diff --cached --quiet; then echo "変更はありません。"; exit 0; fi
MSG="${1:-アイテム更新 $(date '+%Y-%m-%d %H:%M')}"
git -c user.name="${GIT_AUTHOR_NAME:-$(git config user.name || echo int)}" \
    -c user.email="${GIT_AUTHOR_EMAIL:-$(git config user.email || echo int@localhost)}" \
    commit -q -m "$MSG"
echo "commit しました: $MSG"
git remote get-url origin >/dev/null 2>&1 || { echo "origin が未設定です。公開は ./publish.sh で行います。"; exit 0; }
gh auth status >/dev/null 2>&1 || { echo "GitHub にログインしていないため push していません。" >&2; exit 0; }
git push origin main
echo "push しました。"
