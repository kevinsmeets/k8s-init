#!/bin/bash

source "$(dirname -- "${BASH_SOURCE[0]}")/lib/tool-installer.sh"

tool_name=kind
releases_url="https://github.com/kubernetes-sigs/kind/releases"
version_args=(version)

function download_tool {
    download_file "$releases_url/download/v$tool_version/kind-linux-$tool_arch" "$work_dir/kind" .sha256sum
}

install_tool "$@"
