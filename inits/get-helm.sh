#!/bin/bash

source "$(dirname -- "${BASH_SOURCE[0]}")/lib/tool-installer.sh"

tool_name=helm
releases_url="https://github.com/helm/helm/releases"
version_args=(version)

function download_tool {
    download_archive "https://get.helm.sh/helm-v$tool_version-linux-$tool_arch.tar.gz" "linux-$tool_arch/helm" .sha256sum
}

install_tool "$@"
