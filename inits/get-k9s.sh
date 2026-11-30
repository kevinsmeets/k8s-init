#!/bin/bash

source "$(dirname -- "${BASH_SOURCE[0]}")/lib/tool-installer.sh"

tool_name=k9s
releases_url="https://github.com/derailed/k9s/releases"
version_args=(version)

function download_tool {
    download_archive "$releases_url/download/v$tool_version/k9s_Linux_$tool_arch.tar.gz" k9s
}

install_tool "$@"
