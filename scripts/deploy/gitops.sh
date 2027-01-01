#!/usr/bin/env bash
set -euo pipefail
infra=https://github.com/ynkdqe/nda-infra.git
image=ghcr.io/ynkdqe/nda-fe-web-naive
chart=charts/nda-fe
sha=$(git rev-parse HEAD)
fail() { echo "$*" >&2; exit 1; }

check_tag() {
  [[ $1 =~ ^prod-[1-9][0-9]*-[0-9a-f]{8}$ && $1 == *-${sha:0:8} ]] || fail "Invalid release tag for HEAD"
}

infra_auth() {
  : "${INFRA_TOKEN:?Missing infra token}"
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  export GIT_ASKPASS="$tmp/askpass" GIT_TERMINAL_PROMPT=0
  cat > "$GIT_ASKPASS" <<'EOF'
#!/bin/sh
case "$1" in
  *Username*) echo x-access-token ;;
  *Password*) printf '%s\n' "$INFRA_TOKEN" ;;
  *) exit 1 ;;
esac
EOF
  chmod 700 "$GIT_ASKPASS"
  export LC_ALL=C
}

checkout_infra() {
  rm -rf -- "$tmp/infra"
  git -c credential.helper= clone -q --single-branch --branch main "$infra" "$tmp/infra"
}

case "${1:-}" in
  tag)
    [[ $2 == main && $3 =~ ^[1-9][0-9]*$ ]] || fail "Expected main and a numeric build number"
    echo "prod-$3-${sha:0:8}"
    ;;
  base)
    # Other applications also release through nda-infra. Track only our chart.
    infra_auth
    checkout_infra
    git -C "$tmp/infra" rev-parse "HEAD:$chart"
    ;;
  build)
    check_tag "$2"
    builder=nda-fe-builder
    cache_args=()
    case "${BUILDX_CACHE_MODE:-registry}" in
      local) ;; # The named docker-container builder keeps its own cache.
      registry)
        cache="$image:prod-latest-buildcache"
        cache_args=(--cache-from "type=registry,ref=$cache" --cache-to "type=registry,ref=$cache,mode=max")
        ;;
      *) fail "BUILDX_CACHE_MODE must be local or registry" ;;
    esac
    printf '%s\n' "${REGISTRY_PASS:?}" | docker login ghcr.io -u "${REGISTRY_USER:?}" --password-stdin
    trap 'docker logout ghcr.io >/dev/null || true' EXIT
    docker buildx inspect "$builder" >/dev/null 2>&1 ||
      docker buildx create --name "$builder" --driver docker-container
    docker buildx inspect "$builder" --bootstrap
    docker buildx build --builder "$builder" --platform linux/arm64 \
      --build-arg BUILD_MODE=production --progress plain \
      "${cache_args[@]}" \
      -f scripts/deploy/Dockerfile.Production -t "$image:$2" --push .
    docker buildx imagetools inspect "$image:$2"
    ;;
  sso)
    issuer=$(sed -n 's/^VITE_SSO_AUTHORITY=//p' apps/web-naive/.env.production)
    docker run --rm -i node:22-slim node --input-type=module - "${issuer:?}" < scripts/deploy/check-sso.mjs
    ;;
  publish)
    check_tag "$2"
    [[ $3 =~ ^[0-9a-f]{40}$ ]] || fail "Missing infra chart hash"
    infra_auth
    values=$chart/values-prod.yaml
    # Another release may push between clone and push. Recheck from scratch, never force.
    for attempt in 1 2 3; do
      checkout_infra
      [[ $(git -C "$tmp/infra" rev-parse "HEAD:$chart") == "$3" ]] || fail "The $chart chart changed during build"
      # Fail closed if the chart no longer uses the expected release format.
      [[ $(grep -cx 'image:' "$tmp/infra/$values") == 1 ]] || fail "Expected one image block"
      awk -v tag="$2" '
        /^[^[:space:]#]/ { image = ($0 == "image:") }
        image && /^  tag:/ {
          if ($0 !~ /^  tag: "prod-[0-9]+-[0-9a-f]+"$/) exit 1
          $0 = "  tag: \"" tag "\""
          count++
        }
        {print}
        END {if (count != 1) exit 1}
      ' "$tmp/infra/$values" > "$tmp/values" || fail "Unexpected image.tag format"
      cat "$tmp/values" > "$tmp/infra/$values"
      if git -C "$tmp/infra" diff --quiet -- "$values"; then echo "Tag already current"; exit 0; fi
      git -C "$tmp/infra" diff --check -- "$values"
      git -C "$tmp/infra" -c user.name=nda-fe-ci -c user.email=nda-fe-ci@users.noreply.github.com \
        commit -m "deploy(nda-fe): $2" -m "Source: $sha" -- "$values"
      if git -C "$tmp/infra" -c credential.helper= push origin HEAD:refs/heads/main; then exit 0; fi
      echo "Push attempt $attempt failed" >&2
    done
    fail "Unable to push to nda-infra/main"
    ;;
  *) fail "Expected tag, base, build, sso or publish" ;;
esac
