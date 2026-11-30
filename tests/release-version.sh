#!/bin/bash
set -euo pipefail

script="$(cd -- "$(dirname -- "$0")/.." && pwd)/image/release-version.sh"
repo=$(mktemp -d)
trap 'rm -rf -- "$repo"' EXIT
git init -q "$repo"
cd "$repo"
git config user.name test
git config user.email test@example.invalid
git commit --allow-empty -qm baseline
git tag "sha-$(git rev-parse HEAD)"
git tag v12.0.0-rc.1
git tag v01.2.3
git commit --allow-empty -qm merge

expect() {
    local actual
    actual=$(bash "$script" HEAD "$1")
    [[ "$actual" == "$2" ]] || { echo "Expected $2 for $1, got $actual" >&2; exit 1; }
}
expect major v0.1.0
git tag v0.1.9 HEAD^
git tag -a v0.1.10 HEAD^ -m release
expect patch v0.1.11
expect minor v0.2.0
expect major v1.0.0

git tag v0.1.11
git tag v1.0.0 HEAD^
expect major v0.1.11
echo 'Release version tests passed.'
