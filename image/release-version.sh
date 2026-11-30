#!/bin/bash
set -euo pipefail

commit=${1:?pass the release commit}
bump=${2:?pass patch, minor or major}
case "$bump" in
    patch|minor|major) ;;
    *) echo "Invalid version bump: $bump" >&2; exit 1 ;;
esac

first_stable_tag() {
    local tags tag part='(0|[1-9][0-9]*)'
    local stable="^v${part}\.${part}\.${part}$"
    tags=$(git tag --list 'v*' --sort=-version:refname "$@") || return
    while IFS= read -r tag; do
        if [[ "$tag" =~ $stable ]]; then
            printf '%s\n' "$tag"
            return
        fi
    done <<< "$tags"
}

existing=$(first_stable_tag --points-at "$commit")
if [[ -n "$existing" ]]; then
    echo "$existing"
    exit
fi

latest=$(first_stable_tag)
if [[ -z "$latest" ]]; then
    echo v0.1.0
    exit
fi

IFS=. read -r major minor patch <<< "${latest#v}"
case "$bump" in
    major) printf 'v%d.0.0\n' "$((major + 1))" ;;
    minor) printf 'v%s.%d.0\n' "$major" "$((minor + 1))" ;;
    patch) printf 'v%s.%s.%d\n' "$major" "$minor" "$((patch + 1))" ;;
esac
