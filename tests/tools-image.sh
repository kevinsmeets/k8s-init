#!/bin/bash
set -euo pipefail

# shellcheck source=../versions.env
source /usr/local/share/k8s-tools/versions.env

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
[[ "$(id -u)" != 0 && -w "$HOME" ]] || fail "expected a non-root user with a writable home"
case "${1:-}" in
    amd64) machine=3e00 ;;
    arm64) machine=b700 ;;
    *) fail 'pass the expected architecture: amd64 or arm64' ;;
esac
[[ "$(dpkg --print-architecture)" == "$1" ]] || fail "expected a linux/$1 base image"

for tool in kind ctop dive lazydocker kubectl kubectx kubens kubent kubescape ktop jq \
    yq kubeconform kustomize kubetail helm flux cilium k9s testkube kubectl-testkube bash docker tmux; do
    path=$(type -P "$tool") || fail "missing executable: $tool"
    header=$(od -An -tx1 -N20 "$path" | tr -d ' \n')
    case "$tool" in
        kubectx|kubens|kubetail) [[ "$header" == 2321* ]] || fail "expected a script: $tool" ;;
        # ELF64, little-endian; e_machine is at byte offset 18.
        *) [[ "$header" == 7f454c460201* && "${header:36:4}" == "$machine" ]] || fail "$tool is not linux/$1 ELF64" ;;
    esac
done
[[ /usr/local/bin/testkube -ef /usr/local/bin/kubectl-testkube ]] || fail "broken Testkube alias"
kubectl testkube --help >/dev/null

check_version() {
    [[ "${3#v}" == "$2" ]] || fail "$1: expected $2, got '$3'"
}
kubectl_version=$(kubectl version --client -o json | jq -er '.clientVersion.gitVersion')
helm_version=$(helm version --template '{{.Version}}')
k9s_version=$(k9s version --short | awk '$1 == "Version" || $1 == "Version:" {print $2}')
check_version kubectl "$KUBECTL_VERSION" "$kubectl_version"
check_version helm "$HELM_VERSION" "$helm_version"
check_version k9s "$K9S_VERSION" "$k9s_version"
echo "Toolbox smoke test passed."
