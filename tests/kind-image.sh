#!/bin/bash
set -euo pipefail

image=${1:?pass the locally built image tag}
arch=${2:?pass the expected node architecture}
cluster="toolbox-ci-$RANDOM-$RANDOM"
socket=type=bind,src=/var/run/docker.sock,dst=/var/run/docker.sock
gid=$(docker run --rm --mount "$socket" "$image" stat -Lc %g /var/run/docker.sock)

kindctl() {
    docker run --rm --mount "$socket" --group-add "$gid" "$image" kind "$@"
}
existing=$(docker ps -aq --filter "label=io.x-k8s.kind.cluster=$cluster")
[[ -z "$existing" ]] || { echo "Test cluster $cluster already exists" >&2; exit 1; }
trap 'kindctl delete cluster --name "$cluster" || exit 1' EXIT
kindctl create cluster --name "$cluster" --wait 2m
kindctl get kubeconfig --name "$cluster" --internal |
    docker run --rm -i --network kind -e KUBECONFIG=/tmp/kind.conf "$image" bash -euc '
        umask 077; cat > "$KUBECONFIG"
        kubectl wait --for=condition=Ready nodes --all --timeout=2m
        actual=$(kubectl get nodes -o jsonpath="{.items[0].status.nodeInfo.architecture}")
        [[ "$actual" == "$1" ]] || { echo "Expected a $1 node, got $actual" >&2; exit 1; }
        helm list --all-namespaces
    ' bash "$arch"
