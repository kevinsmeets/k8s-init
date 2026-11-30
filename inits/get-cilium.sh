#!/bin/bash

source "$(dirname -- "${BASH_SOURCE[0]}")/lib/tool-installer.sh"

tool_name=cilium
releases_url="https://github.com/cilium/cilium-cli/releases"
version_args=(version --client)

function download_tool {
    download_archive "$releases_url/download/v$tool_version/cilium-linux-$tool_arch.tar.gz" cilium .sha256sum
}

install_tool "$@"
