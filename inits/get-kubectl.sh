#!/bin/bash

source "$(dirname -- "${BASH_SOURCE[0]}")/lib/tool-installer.sh"

tool_name=kubectl
releases_url="https://github.com/kubernetes/kubernetes/releases"
version_args=(version --client)

function download_tool {
    download_file "https://dl.k8s.io/release/v$tool_version/bin/linux/$tool_arch/kubectl" "$work_dir/kubectl" .sha256
}

install_tool "$@"
