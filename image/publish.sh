#!/bin/bash
set -euo pipefail

artifacts=${1:?pass the downloaded artifact directory}
image=${2:?pass the target registry image}
amd="$artifacts/k8s-tools-amd64"
arm="$artifacts/k8s-tools-arm64"
diff -u "$amd/versions.env" "$arm/versions.env"
diff -u <(printf '%s\n' bash docker-cli tmux) <(cut -f1 "$amd/packages.tsv")
diff -u <(cut -f1 "$amd/packages.tsv") <(cut -f1 "$arm/packages.tsv")
{
    echo 'inventory<<END_INVENTORY'
    awk -F '[=[:space:]]+' '/^[A-Z][A-Z0-9_]*_VERSION=/ {
        sub(/_VERSION$/, "", $1)
        tool = tolower($1)
        printf "| `%s` | `%s` |\n", (tool == "fluxcd" ? "flux" : tool), $2
    }' "$amd/versions.env"
    paste "$amd/packages.tsv" "$arm/packages.tsv" | awk -F '\t' '
        NF != 4 || $2 == "" || $4 == "" { print "Invalid runtime package inventory" > "/dev/stderr"; exit 1 }
        $2 == $4 { printf "| `%s` | `%s` |\n", $1, $2; next }
        { printf "| `%s` | AMD64: `%s`; ARM64: `%s` |\n", $1, $2, $4 }'
    echo 'END_INVENTORY'
} >> "$GITHUB_OUTPUT"

digest_of() {
    docker buildx imagetools inspect "$1" --format '{{.Manifest.Digest}}'
}

# Main publishes are serialized. Reuse staging tags instead of leaving three extra tags per release.
staging="$image:staging"
sources=()
for arch in amd64 arm64; do
    docker load -i "$artifacts/k8s-tools-$arch/k8s-tools-$arch.tar"
    docker tag "k8s-tools:ci-$arch" "$staging-$arch"
    docker push "$staging-$arch"
    digest=$(digest_of "$staging-$arch")
    sources+=("$image@$digest")
done

docker buildx imagetools create -t "$staging" "${sources[@]}"
digest=$(digest_of "$staging")
index="$image@$digest"
docker buildx imagetools inspect --raw "$index" | jq -e '
    [.manifests[] | select(.annotations["vnd.docker.reference.type"] != "attestation-manifest")
     | "\(.platform.os)/\(.platform.architecture)"] | sort == ["linux/amd64", "linux/arm64"]' ||
    { echo "Invalid multi-platform index: $index" >&2; exit 1; }

docker buildx imagetools create -t "$image:sha-$GITHUB_SHA" -t "$image:latest" "$index"
for tag in "sha-$GITHUB_SHA" latest; do
    actual=$(digest_of "$image:$tag")
    [[ "$actual" == "$digest" ]] || { echo "$image:$tag points at $actual instead of $digest" >&2; exit 1; }
done
echo "image=$index" >> "$GITHUB_OUTPUT"
