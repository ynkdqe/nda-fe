#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
ci=scripts/deploy/gitops.sh
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
# Only local Git transport is permitted, even if the URL rewrite fails.
export GIT_ALLOW_PROTOCOL=file GIT_CONFIG_GLOBAL="$tmp/config" GIT_CONFIG_NOSYSTEM=1
export INFRA_TOKEN=dummy
git init -q -b main "$tmp/origin"
git config --global url."$tmp/origin".insteadOf https://github.com/ynkdqe/nda-infra.git
git -C "$tmp/origin" config receive.denyCurrentBranch updateInstead
values=charts/nda-fe/values-prod.yaml
mkdir -p "$tmp/origin/charts/nda-fe"
printf 'image:\n  tag: "prod-10-48ff9b02"\nother:\n  tag: "keep"\n' > "$tmp/origin/$values"
seed() {
  git -C "$tmp/origin" add .
  git -C "$tmp/origin" -c user.name=test -c user.email=test@example.org commit -qm seed
}
reject() { if "$@"; then echo "Unexpected success" >&2; exit 1; fi; }
seed
base=$(bash "$ci" base)
reject bash "$ci" tag dev 11
tag=$(bash "$ci" tag main 11)
[[ $tag == prod-11-$(git rev-parse HEAD | cut -c1-8) ]]
reject bash "$ci" publish prod-latest "$base"
bash "$ci" publish "$tag" "$base"
grep -Fx "  tag: \"$tag\"" "$tmp/origin/$values"
grep -Fx '  tag: "keep"' "$tmp/origin/$values"
next=$(bash "$ci" base)
[[ $next != "$base" ]]
bash "$ci" publish "$tag" "$next"
[[ $(bash "$ci" base) == "$next" ]]
# A BE release during the FE build must not block the FE release.
mkdir -p "$tmp/origin/charts/nda-be"
echo be > "$tmp/origin/charts/nda-be/values-prod.yaml"
seed
[[ $(bash "$ci" base) == "$next" ]]
# Once, a competing release lands between clone and push, so the push is rejected.
cat > "$tmp/origin/.git/hooks/pre-receive" <<'HOOK'
#!/bin/sh
[ -e "$GIT_DIR/raced" ] && exit 0
touch "$GIT_DIR/raced"
unset GIT_QUARANTINE_PATH GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
commit=$(git -c user.name=test -c user.email=test@example.org commit-tree -p HEAD -m race "HEAD^{tree}")
git update-ref refs/heads/main "$commit"
exit 1
HOOK
chmod +x "$tmp/origin/.git/hooks/pre-receive"
tag=$(bash "$ci" tag main 12)
bash "$ci" publish "$tag" "$next"
[[ -e "$tmp/origin/.git/raced" ]]
git -C "$tmp/origin" log --format=%s | grep -x race
grep -Fx "  tag: \"$tag\"" "$tmp/origin/$values"
reject bash "$ci" publish "$(bash "$ci" tag main 13)" "$base"
printf 'image:\n  repository: xyz\nother:\n  tag: "keep"\n' > "$tmp/origin/$values"
seed
reject bash "$ci" publish "$tag" "$(bash "$ci" base)"
# Exercise the build command without a real registry or Docker daemon.
export DOCKER_LOG="$tmp/docker.log"
cat > "$tmp/docker" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$DOCKER_LOG"
if [[ $1 == login ]]; then cat >/dev/null; fi
if [[ $1 == buildx && $2 == build ]]; then exit "${BUILD_RC:-0}"; fi
EOF
chmod +x "$tmp/docker"
export PATH="$tmp:$PATH" REGISTRY_USER=test REGISTRY_PASS=dummy
[[ $(command -v docker) == "$tmp/docker" ]]
export BUILDX_CACHE_MODE=local
bash "$ci" build "$tag"
if grep -Eq -- '--cache-(to|from)' "$DOCKER_LOG"; then
  echo 'Local mode should use the persistent builder only' >&2
  exit 1
fi
grep -F -- "--platform linux/arm64" "$DOCKER_LOG" | grep -F -- "-t ghcr.io/ynkdqe/nda-fe-web-naive:$tag --push ."
grep -F "buildx imagetools inspect ghcr.io/ynkdqe/nda-fe-web-naive:$tag" "$DOCKER_LOG"
reject env BUILDX_CACHE_MODE=invalid bash "$ci" build "$tag"
BUILDX_CACHE_MODE=registry bash "$ci" build "$tag"
grep -F -- "--cache-from type=registry" "$DOCKER_LOG" | grep -F -- "--cache-to type=registry" | grep -F "prod-latest-buildcache,mode=max"
export BUILD_RC=1
reject bash "$ci" build "$tag"
[[ $(tail -1 "$DOCKER_LOG") == "logout ghcr.io" ]]
if [[ -n ${1:-} ]]; then
  cp "$1/$values" "$tmp/origin/$values"
  seed
  bash "$ci" publish "$tag" "$(bash "$ci" base)"
  helm template nda-fe-prod "$1/charts/nda-fe" -n nda-fe-prod -f "$tmp/origin/$values" > "$tmp/rendered"
  grep -F "ghcr.io/ynkdqe/nda-fe-web-naive:$tag" "$tmp/rendered"
fi
echo "GitOps local tests passed"
