#!/usr/bin/env bash
# Atelier · 一键上架 GitHub + 提 PR 到 awesome-dsh-plugin
#
#   GITHUB_TOKEN=ghp_xxx ./scripts/publish.sh                 # 建仓库 + 推代码 + topics + Release
#   GITHUB_TOKEN=ghp_xxx ./scripts/publish.sh --pr            # 上面全部 + 提 PR（仓库需满 1 天）
#
# token 需要 repo 权限（classic）或 Contents+Issues 读写（fine-grained）。
set -euo pipefail

REPO_NAME="dsh-skin-atelier"
TAG="v0.2.0"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARBALL="$REPO_DIR/../atelier-release/dist/dsh-skin-atelier-0.2.0.tgz"
API="https://api.github.com"
UPSTREAM="awesome-dsh-plugin/awesome-dsh-plugin"

: "${GITHUB_TOKEN:?请先设置 GITHUB_TOKEN，例如 GITHUB_TOKEN=ghp_xxx ./scripts/publish.sh}"
command -v jq >/dev/null || { echo "需要 jq"; exit 1; }

api() { # api METHOD PATH [BODY]
  local method="$1" path="$2" body="${3:-}"
  if [ -n "$body" ]; then
    curl -sS -X "$method" "$API$path" \
      -H "Authorization: Bearer $GITHUB_TOKEN" \
      -H "Accept: application/vnd.github+json" \
      -H "X-GitHub-Api-Version: 2022-11-28" \
      -d "$body"
  else
    curl -sS -X "$method" "$API$path" \
      -H "Authorization: Bearer $GITHUB_TOKEN" \
      -H "Accept: application/vnd.github+json" \
      -H "X-GitHub-Api-Version: 2022-11-28"
  fi
}

OWNER="$(api GET /user | jq -r '.login')"
[ -n "$OWNER" ] && [ "$OWNER" != "null" ] || { echo "token 无效"; exit 1; }
echo "→ 账号：$OWNER"

# 1. 仓库（不存在才建）
if api GET "/repos/$OWNER/$REPO_NAME" | jq -e '.id' >/dev/null 2>&1; then
  echo "→ 仓库已存在：https://github.com/$OWNER/$REPO_NAME"
else
  api POST /user/repos "$(jq -n --arg n "$REPO_NAME" '{
    name: $n,
    description: "Atelier — a warm paper-and-ink skin with liquid-glass surfaces for DeepSeek Harness",
    homepage: "https://awesome-dsh-plugin.com",
    private: false,
    has_issues: true,
    has_wiki: false
  }')" | jq -r '"→ 已创建：" + .html_url'
fi

# 2. 推代码（token 只出现在 URL 里，不落盘）
cd "$REPO_DIR"
git remote remove origin >/dev/null 2>&1 || true
git remote add origin "https://github.com/$OWNER/$REPO_NAME.git"
git branch -M main
git push -q "https://x-access-token:${GITHUB_TOKEN}@github.com/$OWNER/$REPO_NAME.git" main --tags
echo "→ 代码已推送（含 tag ${TAG}）"

# 3. topics
api PUT "/repos/$OWNER/$REPO_NAME/topics" '{"names":["dsh-plugin","dsh-skin","deepseek-harness","theme"]}' >/dev/null
echo "→ topics 已设置"

# 4. Release + 附件
if api GET "/repos/$OWNER/$REPO_NAME/releases/tags/$TAG" | jq -e '.id' >/dev/null 2>&1; then
  echo "→ Release $TAG 已存在"
else
  REL_ID="$(api POST "/repos/$OWNER/$REPO_NAME/releases" "$(jq -n --arg t "$TAG" '{
    tag_name: $t,
    name: "Atelier 0.2.0",
    body: "暖白纸感 + 液体玻璃的 DSH 皮肤。",
    draft: false,
    prerelease: false
  }')" | jq -r '.id')"
  if [ -f "$TARBALL" ]; then
    curl -sS -X POST "https://uploads.github.com/repos/$OWNER/$REPO_NAME/releases/$REL_ID/assets?name=dsh-skin-atelier-0.2.0.tgz" \
      -H "Authorization: Bearer $GITHUB_TOKEN" \
      -H "Content-Type: application/gzip" \
      --data-binary "@$TARBALL" | jq -r '"→ Release 附件：" + .browser_download_url'
  fi
fi

# 5. 可选：提 PR
if [ "${1:-}" = "--pr" ]; then
  CREATED="$(api GET "/repos/$OWNER/$REPO_NAME" | jq -r '.created_at')"
  AGE_DAYS="$(( ( $(date +%s) - $(date -j -f "%Y-%m-%dT%H:%M:%SZ" "$CREATED" +%s) ) / 86400 ))"
  if [ "$AGE_DAYS" -lt 1 ]; then
    echo "⚠️  仓库创建不足 1 天（$AGE_DAYS 天），awesome-dsh-plugin 的 CI 会拒。明天再来跑 --pr。"
    exit 0
  fi

  BRANCH="add-dsh-skin-atelier"

  # 已经提过就直接收工
  EXISTING="$(api GET "/repos/$UPSTREAM/pulls?state=open&head=${OWNER}:${BRANCH}" | jq -r 'if length > 0 then .[0].html_url else "" end')"
  if [ -n "$EXISTING" ]; then
    echo "→ PR 已存在：$EXISTING"
    exit 0
  fi

  echo "→ fork $UPSTREAM"
  api POST "/repos/$UPSTREAM/forks" '{}' >/dev/null || true
  for i in $(seq 1 40); do
    api GET "/repos/$OWNER/awesome-dsh-plugin" | jq -e '.id' >/dev/null 2>&1 && break
    sleep 3
  done

  BASE="$(api GET "/repos/$UPSTREAM" | jq -r '.default_branch')"

  # 分支得先建：create-or-update-contents 不会替你建分支
  if ! api GET "/repos/$OWNER/awesome-dsh-plugin/git/ref/heads/$BRANCH" | jq -e '.ref' >/dev/null 2>&1; then
    SHA="$(api GET "/repos/$OWNER/awesome-dsh-plugin/git/ref/heads/$BASE" | jq -r '.object.sha')"
    api POST "/repos/$OWNER/awesome-dsh-plugin/git/refs" "$(jq -n --arg r "refs/heads/$BRANCH" --arg s "$SHA" '{ref: $r, sha: $s}')" >/dev/null
    echo "→ 已建分支 $BRANCH"
  fi

  FILE="data/plugins/${OWNER}__${REPO_NAME}.yml"
  ENTRY="$(cat "$REPO_DIR/../atelier-release/market/entry.yml" | sed "s/OWNER/$OWNER/g")"
  B64="$(printf '%s' "$ENTRY" | base64 | tr -d '\n')"
  OLD_SHA="$(api GET "/repos/$OWNER/awesome-dsh-plugin/contents/$FILE?ref=$BRANCH" | jq -r '.sha // empty')"
  api PUT "/repos/$OWNER/awesome-dsh-plugin/contents/$FILE" "$(jq -n \
    --arg m "Add $REPO_NAME" --arg c "$B64" --arg b "$BRANCH" --arg s "$OLD_SHA" \
    '{message: $m, content: $c, branch: $b} + (if $s == "" then {} else {sha: $s} end)')" >/dev/null
  echo "→ 已提交 $FILE"

  PR_BODY="$(sed "s/OWNER/$OWNER/g" "$REPO_DIR/../atelier-release/market/PR.md")"
  api POST "/repos/$UPSTREAM/pulls" "$(jq -n \
    --arg title "Add ${REPO_NAME} (Atelier · 工坊)" \
    --arg head "$OWNER:add-dsh-skin-atelier" \
    --arg body "$PR_BODY" \
    '{title: $title, head: $head, base: "main", body: $body}')" | jq -r '"→ PR：" + .html_url'
fi

echo "✅ 完成：https://github.com/$OWNER/$REPO_NAME"
