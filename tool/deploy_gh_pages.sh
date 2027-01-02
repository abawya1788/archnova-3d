#!/usr/bin/env bash
# Publish the Flutter web build to GitHub Pages.
#
# The site lives at https://<owner>.github.io/archnova-3d/, i.e. under a
# sub-path. Building without --base-href makes index.html ask for
# /main.dart.js at the domain root, so every asset 404s and the page stays
# blank. GitHub Pages also has no SPA rewrite: a deep link such as
# /archnova-3d/projects has to be answered by 404.html, which must be a copy of
# index.html so the router can boot and take over.
#
#   tool/deploy_gh_pages.sh            # build, commit, push
#   tool/deploy_gh_pages.sh --no-push  # build and commit only
#   tool/deploy_gh_pages.sh --skip-build --no-push
set -euo pipefail

BASE_HREF="/archnova-3d/"
BRANCH="gh-pages"
REPO_ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
BUILD_DIR="$REPO_ROOT/build/web"

push=1
build=1
for arg in "$@"; do
  case "$arg" in
    --no-push) push=0 ;;
    --skip-build) build=0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

if [[ $build -eq 1 ]]; then
  # `.env` carries the Supabase URL and publishable key; both are public by
  # design and RLS is what protects the data, so the deployed bundle embeds them.
  if [[ -f "$REPO_ROOT/.env" ]]; then
    echo "==> flutter build web --base-href $BASE_HREF --dart-define-from-file=.env"
    (cd "$REPO_ROOT" && flutter build web --release --base-href "$BASE_HREF" \
      --dart-define-from-file=.env)
  else
    echo "==> flutter build web --base-href $BASE_HREF (mock data)"
    (cd "$REPO_ROOT" && flutter build web --release --base-href "$BASE_HREF")
  fi
fi

worktree="$(mktemp -d)/gh-pages"
cleanup() { git -C "$REPO_ROOT" worktree remove --force "$worktree" >/dev/null 2>&1 || true; }
trap cleanup EXIT

echo "==> staging $BRANCH in $worktree"
git -C "$REPO_ROOT" worktree add --force "$worktree" "$BRANCH" >/dev/null 2>&1 ||
  git -C "$REPO_ROOT" worktree add --force -B "$BRANCH" "$worktree" origin/$BRANCH

# Replace everything except the worktree metadata, then drop in the new build.
find "$worktree" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
cp -r "$BUILD_DIR"/. "$worktree"/
cp "$worktree/index.html" "$worktree/404.html"   # SPA fallback for deep links
touch "$worktree/.nojekyll"                      # keep Jekyll's hands off the assets

cd "$worktree"
git add -A
if git diff --cached --quiet; then
  echo "==> $BRANCH already matches this build, nothing to commit"
else
  git commit -q -m "Deploy ArchNova 3D web build ($(git -C "$REPO_ROOT" rev-parse --short HEAD))"
  echo "==> committed $(git rev-parse --short HEAD)"
fi

if [[ $push -eq 1 ]]; then
  echo "==> pushing $BRANCH"
  git push origin "$BRANCH"
fi
