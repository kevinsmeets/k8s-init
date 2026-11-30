#!/bin/bash
set -euo pipefail

# renovate: datasource=helm depName=headlamp registryUrl=https://kubernetes-sigs.github.io/headlamp/
headlamp_chart_version=0.46.0

usage() {
    echo "Usage: $0 [--port-forward]"
    echo "Install or update Headlamp in the current Kubernetes context."
    echo "  --port-forward  Also serve Headlamp at http://localhost:8080 until Ctrl-C."
}

if [[ $# -gt 1 ]]; then
    usage >&2
    exit 1
fi
case "${1:-}" in
    '') port_forward=false ;;
    --port-forward) port_forward=true ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 1 ;;
esac

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

echo "Installing Headlamp..."
helm upgrade --install headlamp headlamp \
    --repo https://kubernetes-sigs.github.io/headlamp/ \
    --version "$headlamp_chart_version" \
    --namespace headlamp --create-namespace \
    --reset-values --values "$script_dir/headlamp-values.yaml" \
    --wait --timeout 3m

echo
echo "Use this token to log in to Headlamp with cluster-admin access:"
kubectl -n headlamp create token headlamp-admin --duration=12h
echo
echo "Headlamp URL: http://localhost:8080"
echo "Run 'kubectl -n headlamp port-forward --address 127.0.0.1 svc/headlamp 8080:80' to access Headlamp."

if [[ "$port_forward" == true ]]; then
    exec kubectl -n headlamp port-forward --address 127.0.0.1 svc/headlamp 8080:80
fi
