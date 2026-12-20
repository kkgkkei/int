#!/usr/bin/env bash
# 定期更新用: data/items.json と images/ を検証し、変更があれば commit して push する。
# アイテムの追加・編集は data/items.json を直接編集し、画像を images/<ASIN>.jpg に置く。
# Instagram / Threads の活用例は、そのアイテムに "examples": [{"platform":"instagram","url":"https://www.instagram.com/p/XXXX/","author":"@handle","caption":"..."}] を足すだけ（URL から自動判定）。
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
    # 活用例（任意）: examples は [{platform, url, author, caption}] の配列。platform は URL から判定してもよい
    exs = it.get("examples", [])
    if not isinstance(exs, list):
        errs.append(f"examples が配列ではありません: {a}")
        exs = []
    ig_re = re.compile(r"^https://(?:www\.)?instagram\.com/(?:[A-Za-z0-9._]+/)?(?:p|reel|reels|tv)/[A-Za-z0-9_-]+/?(?:\?.*)?$")
    th_re = re.compile(r"^https://(?:www\.)?threads\.(?:com|net)/@[A-Za-z0-9._]+/post/[A-Za-z0-9_-]+/?(?:\?.*)?$")
    seen_urls = set()
    for ex in exs:
        if not isinstance(ex, dict):
            errs.append(f"examples の要素が不正: {a}"); continue
        url = ex.get("url", "")
        plat = ex.get("platform") or ("instagram" if ig_re.match(url) else "threads" if th_re.match(url) else "")
        if plat not in ("instagram", "threads"):
            errs.append(f"examples の platform が不正: {a} {plat!r}")
        elif plat == "instagram" and not ig_re.match(url):
            errs.append(f"Instagram の投稿URLではありません: {a} {url}")
        elif plat == "threads" and not th_re.match(url):
            errs.append(f"Threads の投稿URLではありません: {a} {url}")
        if url in seen_urls: errs.append(f"examples のURLが重複: {a} {url}")
        seen_urls.add(url)
        if not ex.get("caption"): errs.append(f"examples の caption が空: {a} {url}")
if errs:
    print("\n".join(errs), file=sys.stderr); sys.exit(1)
n_ex = sum(1 for it in d["items"] if it.get("examples"))
n_ig = sum(1 for it in d["items"] for ex in (it.get("examples") or []) if isinstance(ex, dict) and "instagram.com" in ex.get("url", ""))
n_th = sum(1 for it in d["items"] for ex in (it.get("examples") or []) if isinstance(ex, dict) and "threads." in ex.get("url", ""))
print(f"OK: {len(d['items'])} items / 活用例あり {n_ex} items (Instagram {n_ig}, Threads {n_th})")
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
