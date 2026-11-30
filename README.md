# k8s-init

[![GitHub Actions](https://github.com/kevinsmeets/k8s-init/actions/workflows/ci.yml/badge.svg)](https://github.com/kevinsmeets/k8s-init/actions)

A comprehensive bundle of Kubernetes CLI tools and automation scripts for bootstrapping a complete Kubernetes development environment with [KinD (Kubernetes in Docker)](https://kind.sigs.k8s.io/).

## Overview

`k8s-init` simplifies Kubernetes development setup by:

- **Installing 20+ essential tools** — KinD, kubectl, Helm, Flux CD, Cilium, k9s, and more
- **Creating a local Kubernetes cluster** — Using KinD for lightweight, containerized Kubernetes testing
- **Automating dependency updates** — Using [Renovate](https://github.com/renovatebot/renovate) to keep tool versions current
- **Ensuring code quality** — With continuous integration checks ([ShellCheck](https://github.com/koalaman/shellcheck), tool validation)

## Quick Start

### Prerequisites

- Docker installed and running
- Bash 4+
- `curl`, standard Linux utilities, and `tar`

### Run Full Setup

```bash
./get-k8s.sh
```

This single command:
1. Verifies Docker is installed
2. Installs all 20 tools (see `versions.env` for tool list)
3. Creates a local KinD cluster named `k8s`
4. Installs cluster components (Flux CD, metrics server, Headlamp, etc.)

### Use the toolbox image instead

To work with an existing cluster without installing tools on the host, use
`ghcr.io/kevinsmeets/k8s-tools`. The image contains all 20 CLIs pinned in
[`versions.env`](./versions.env), plus Bash, tmux and the Docker client. It runs
as a non-root user (UID 1000) and does not create a cluster. Multi-platform
releases support `linux/amd64` and `linux/arm64` under the same tag.
[Docker Desktop](https://docs.docker.com/desktop/) on Apple Silicon selects the Linux ARM64 image automatically; don't
force `--platform linux/amd64` or set `DOCKER_DEFAULT_PLATFORM=linux/amd64`.
Older AMD64-only release digests remain AMD64-only.

```bash
image=ghcr.io/kevinsmeets/k8s-tools:latest
docker pull "$image"
docker run --rm "$image" dpkg --print-architecture   # arm64 on Apple Silicon
docker run --rm "$image" kubectl version --client
docker run --rm -it "$image"    # interactive Bash

# Use your existing kubeconfig without copying it into the image
docker run --rm -it -e KUBECONFIG=/tmp/kubeconfig \
  --mount "type=bind,src=$HOME/.kube/config,dst=/tmp/kubeconfig,readonly" \
  "$image" k9s
```

The kubeconfig must be readable by the container user. If it references external
certificate files or an authentication plugin, those must also be available in
the container. The API server must be reachable from inside the container:
`127.0.0.1` normally refers to the container, not the host. Docker-backed tools
such as KinD need access to a separately supplied Docker daemon; the image does
not start one or mount the host socket.

To create a local cluster with the image, follow [Run a KinD cluster from the toolbox](./KIND-TOOLBOX.md). It covers Docker socket access, the internal kubeconfig, and connecting kubectl, Helm and k9s without exposing the socket to them.

The [image workflow](./.github/workflows/tools-image.yml) builds and tests each
architecture on a native Linux runner. PRs to `main` never publish. On a push to
`main` (including a merged Renovate update), it combines both tested images into
one GHCR index tagged `latest` and `sha-<full-commit>`. Use the SHA tag or index digest when you need a
specific build. For anonymous pulls, the package owner must make the GHCR
package public after the first publish.

After a PR merges to `main` and its image is successfully published, the same
workflow publishes a [GitHub Release](https://github.com/kevinsmeets/k8s-init/releases)
with a matching Git and GHCR version tag, starting at `v0.1.0` (for example,
`docker pull ghcr.io/kevinsmeets/k8s-tools:v0.1.0`). Each release links to the merged PR and its diff,
gives a `docker pull` command pinned to the multi-platform index digest, and lists the CLI
versions from that commit plus the Bash, Docker CLI and tmux package versions
from both tested images (with architecture labels when they differ). Direct
pushes still publish `latest` and `sha-<full-commit>` images but do not get a
numbered release. Existing SHA-tagged releases remain available.

After `v0.1.0`, each merged PR bumps the patch version by default (`v0.1.1`).
For a larger bump, create the `release:minor` and `release:major` labels in
GitHub and apply the appropriate one to the PR **before merging**. From
`v0.1.1`, those labels produce `v0.2.0` or `v1.0.0`, respectively. Major wins
if both labels are present. Rerunning a completed release does not allocate
another version or move its versioned image tag.

To reproduce the image check locally from the repository root:

```bash
arch=arm64  # use amd64 on an Intel/AMD machine
docker buildx build --platform "linux/$arch" --load -t k8s-tools:local .
docker run --rm -i --network none k8s-tools:local bash -s -- "$arch" < tests/tools-image.sh
```

If your network uses a private HTTPS proxy CA, add
`--secret id=build-ca-bundle,src=/etc/ssl/certs/ca-certificates.crt` to the build
command, using the path to your trusted PEM bundle. It is mounted only while
downloading the tools and is not included in the image.

## Tool Installation

### Individual Tool Installation

Each tool has its own installer script in the `inits/` directory:

```bash
# View help for a tool
./inits/get-helm.sh --help

# Install or update a tool to a specific version
./inits/get-helm.sh --version 3.22.1

# Replace an existing installation
./inits/get-helm.sh --version 3.22.1 --uninstall-current
```

### Available Tools

All tool versions are centralized in [`versions.env`](./versions.env):

| Tool | Purpose |
|------|---------|
| **[kind](https://github.com/kubernetes-sigs/kind)** | Kubernetes in Docker cluster creation |
| **[kubectl / Kubernetes](https://github.com/kubernetes/kubernetes)** | Kubernetes command-line tool and cluster platform |
| **[Helm](https://github.com/helm/helm)** | Kubernetes package manager |
| **[Flux CD](https://github.com/fluxcd/flux2)** | GitOps for Kubernetes |
| **[Cilium CLI](https://github.com/cilium/cilium-cli)** / **[Cilium](https://github.com/cilium/cilium)** | CLI for Kubernetes networking and security |
| **[k9s](https://github.com/derailed/k9s)** | Terminal UI for Kubernetes |
| **[Kustomize](https://github.com/kubernetes-sigs/kustomize)** | Kubernetes configuration management |
| **[kubectx / kubens](https://github.com/ahmetb/kubectx)** | Switch contexts and namespaces |
| **[kube-no-trouble](https://github.com/doitintl/kube-no-trouble)** | Deprecation checker |
| **[Kubescape](https://github.com/kubescape/kubescape)** | Kubernetes security scanner |
| **[kubetail](https://github.com/johanhaleby/kubetail)** | Tail logs from multiple pods |
| **[dive](https://github.com/wagoodman/dive)** | Docker image explorer |
| **[lazydocker](https://github.com/jesseduffield/lazydocker)** | Docker terminal UI |
| **[ctop](https://github.com/bcicen/ctop)** | Container metrics |
| **[ktop](https://github.com/vladimirvivien/ktop)** | Kubernetes top (node metrics) |
| **[kubeconform](https://github.com/yannh/kubeconform)** | Kubernetes manifest validator |
| **[jq](https://github.com/jqlang/jq)** | JSON processor |
| **[yq](https://github.com/mikefarah/yq)** | YAML processor |
| **[Testkube](https://github.com/kubeshop/testkube)** | Kubernetes testing framework |

### Installation Options

- `--version` (`-v`) — Specify the release version (required)
- `--uninstall-current` (`-u`) — Replace an existing installation
- `--help` (`-h`) — Display usage without downloading

All scripts run as your normal user and invoke `sudo` only when necessary. The default install directory is `/usr/local/bin`; use `INSTALL_DIR` environment variable to install elsewhere.

The versioned CLI installers detect Linux `x86_64` or `aarch64` for standalone
installs. KinD, kubectl, Helm and Cilium also verify their upstream per-asset
SHA-256 checksums before installation. On macOS, use the toolbox image; the
installers download Linux binaries.

### Cluster Components

The full bootstrap also deploys these projects into the cluster:

| Project | Purpose |
|---------|---------|
| **[Flux CD](https://github.com/fluxcd/flux2)** | GitOps controllers |
| **[Headlamp](https://github.com/kubernetes-sigs/headlamp)** | Kubernetes web UI |
| **[Metrics Server](https://github.com/kubernetes-sigs/metrics-server)** | Resource metrics for nodes and pods |
| **[kube-state-metrics](https://github.com/kubernetes/kube-state-metrics)** | Metrics about Kubernetes object state |
| **[Prometheus Node Exporter](https://github.com/prometheus/node_exporter)** | Node metrics, deployed with manifests from [bibinwilson/kubernetes-node-exporter](https://github.com/bibinwilson/kubernetes-node-exporter) |

### Supporting Projects and Automation

The setup scripts, toolbox image, tests, and release workflows also use these projects:

| Project | Purpose |
|---------|---------|
| **[Docker Engine](https://github.com/moby/moby)** and **[Docker CLI](https://github.com/docker/cli)** | Run containers and KinD nodes |
| **[Docker Buildx](https://github.com/docker/buildx)** and **[BuildKit](https://github.com/moby/buildkit)** | Build and publish multi-platform toolbox images |
| **[Debian](https://www.debian.org/)** and **[Ubuntu](https://ubuntu.com/)** | Toolbox base image and host/CI environments |
| **[GNU Bash](https://www.gnu.org/software/bash/)** and **[bash-completion](https://github.com/scop/bash-completion)** | Shell scripting, interactive use, and tool completion; the host Docker completion script comes from [Docker CE](https://github.com/docker/docker-ce) |
| **[tmux](https://github.com/tmux/tmux)** | Terminal multiplexer included in the toolbox |
| **[curl](https://curl.se/)** and **[GNU Wget](https://www.gnu.org/software/wget/)** | Download tools and Kubernetes manifests |
| **[Git](https://git-scm.com/)** and **[GitHub CLI](https://github.com/cli/cli)** | Version control, release version selection, and GitHub API access |
| **[Renovate](https://github.com/renovatebot/renovate)** | Automated dependency updates |
| **[ShellCheck](https://github.com/koalaman/shellcheck)** | Shell script analysis |
| **[GNU Coreutils](https://www.gnu.org/software/coreutils/)**, **[Findutils](https://www.gnu.org/software/findutils/)**, and **[Diffutils](https://www.gnu.org/software/diffutils/)** | File handling, checksums, file searches, and comparisons |
| **[GNU Grep](https://www.gnu.org/software/grep/)**, **[sed](https://www.gnu.org/software/sed/)**, and **[awk](https://pubs.opengroup.org/onlinepubs/9799919799/utilities/awk.html)** | Text processing with standard command-line utilities |
| **[GNU tar](https://www.gnu.org/software/tar/)** and **[gzip](https://www.gnu.org/software/gzip/)** | Archive creation, compression, and extraction |
| **[APT](https://salsa.debian.org/apt-team/apt)**, **[dpkg](https://www.dpkg.org/)**, and **[ca-certificates](https://salsa.debian.org/debian/ca-certificates)** | System packages and trusted CA certificates |
| **[sudo](https://www.sudo.ws/)** and **[shadow-utils](https://github.com/shadow-maint/shadow)** | Privileged installation and container user setup |

Our [GitHub Actions](https://docs.github.com/en/actions) workflows use these open-source actions:

- [actions/checkout](https://github.com/actions/checkout) — Check out the repository.
- [actions/upload-artifact](https://github.com/actions/upload-artifact) and [actions/download-artifact](https://github.com/actions/download-artifact) — Transfer tested images and inventories between jobs.
- [docker/login-action](https://github.com/docker/login-action) — Authenticate image publishing to [GitHub Container Registry](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry).
- [ludeeus/action-shellcheck](https://github.com/ludeeus/action-shellcheck) — Run ShellCheck in CI.
- [softprops/action-gh-release](https://github.com/softprops/action-gh-release) — Publish GitHub Releases.

## Dependency Management with Renovate

This repository uses [Renovate](https://docs.renovatebot.com/) to automatically manage tool versions and create pull requests when updates are available.

### How It Works

1. **Version Centralization** — All tool versions are defined in [`versions.env`](./versions.env)
2. **Automated Detection** — Renovate scans GitHub tool releases and the Headlamp Helm repository every Monday
3. **Pull Requests** — Updates are grouped by tool category (Kubernetes, Infrastructure)
4. **CI Validation** — All PRs run through automated tests before merging
5. **Easy Updates** — Simply merge Renovate PRs to keep tools current

### Configuration

- **[renovate.json](./renovate.json)** — Renovate configuration file
- **[versions.env](./versions.env)** — Centralized version management

The Headlamp Helm chart is pinned separately in [`inits/get-headlamp.sh`](./inits/get-headlamp.sh)
and tracked by Renovate's Helm datasource. It is a cluster component and is not
installed in the CLI toolbox image.

See [Renovate documentation](https://docs.renovatebot.com/) for advanced configuration options.

## Continuous Integration

This repository runs automated tests on every commit:

```bash
bash tests/tool-installers.sh
bash tests/headlamp.sh
```

### CI Checks

- **ShellCheck** — Validates shell script syntax and best practices
- **Tool Installer Tests** — Exercise the shared-library installers with mocked downloads and real extraction
- **Headlamp Installer Tests** — Check reruns, access instructions, port forwarding, and failure handling offline
- **Integration Tests** — Validate the host setup against a live KinD cluster
- **Toolbox Image Test** — Builds with real downloads, then checks the final image offline, including its non-root user, CLI availability, Testkube alias and pinned kubectl, Helm and k9s versions

All CI results are visible in [GitHub Actions](https://github.com/kevinsmeets/k8s-init/actions).

## Architecture

### Key Directories

- `inits/` — Individual tool installer scripts
- `inits/lib/` — Shared installer utilities and helpers
- `kind/` — KinD cluster creation scripts
- `tests/` — Offline test suite for validation
- `.github/workflows/` — CI/CD pipeline configuration

### Shared Installer Library

Most installers use `inits/lib/tool-installer.sh`, which provides:
- Argument validation
- Release URL verification
- Download and extraction
- Safe binary replacement
- Temporary directory cleanup
- Version output validation

## Usage Examples

### Full Environment Setup

```bash
# Install Docker, create cluster, and deploy all tools
./get-k8s.sh

# Access Headlamp at http://localhost:8080
kubectl -n headlamp port-forward --address 127.0.0.1 svc/headlamp 8080:80
```

### Headlamp Kubernetes UI

[Headlamp](https://headlamp.dev/) replaces the
[deprecated Kubernetes Dashboard](https://kubernetes.io/docs/tasks/access-application-cluster/web-ui-dashboard/).
The bootstrap installs the pinned official Helm chart as release `headlamp` in
namespace `headlamp`, waits for readiness, and prints a login token. To install
or update it independently (requires Helm, kubectl, and a cluster-admin context):

```bash
./inits/get-headlamp.sh

# Install/update and start a foreground port-forward (Ctrl-C to stop)
./inits/get-headlamp.sh --port-forward
```

Open <http://localhost:8080> while the port-forward is running and paste the token.
To generate another token:

```bash
kubectl -n headlamp create token headlamp-admin --duration=12h
```

The `headlamp-admin` login has full cluster-admin permissions for local development;
use a service account with narrower RBAC permissions for shared clusters. Tokens
request a 12-hour lifetime; the API server controls their expiration. The Headlamp
pod uses a separate service account without a cluster-admin binding, and users
must log in with their own token. The service is ClusterIP and port forwarding
binds to localhost. Re-running the installer reconciles the release and its login
RBAC using [`inits/headlamp-values.yaml`](./inits/headlamp-values.yaml).

If KinD reports `ImagePullBackOff` with `x509: certificate signed by unknown authority`
behind an HTTPS proxy, configure the nodes to trust your proxy CA. Alternatively,
pull the chart's image from `ghcr.io/headlamp-k8s/headlamp` with Docker on the host,
then run `kind load docker-image <image>:<tag> --name k8s` and rerun the installer.

For a cluster created with an older checkout, install Headlamp first and verify
you can log in. The installer leaves the existing Dashboard resources in place.
To remove the old installation, check that the `admin-user` binding belongs to
the old `kubernetes-dashboard:admin-user` service account, then delete it and the
Dashboard namespace:

```bash
kubectl get clusterrolebinding admin-user -o yaml
# After verifying the binding's subject:
kubectl delete clusterrolebinding admin-user
kubectl delete namespace kubernetes-dashboard
```

To uninstall Headlamp, including its login service account and cluster role binding:

```bash
helm uninstall headlamp --namespace headlamp
```

### Update a Single Tool

```bash
# Update Helm to a newer version
./inits/get-helm.sh --version 3.23.0 --uninstall-current

# Verify installation
helm version
```

### Use KinD Cluster

```bash
# Interact with the cluster
kubectl get nodes
kubectl get pods --all-namespaces

# Deploy applications using Helm
helm install my-release bitnami/nginx --namespace default
```

The Helm application example uses [Bitnami charts](https://github.com/bitnami/charts).

## Contributing

To add or update a tool:

1. Create or update the installer script in `inits/get-<tool>.sh`
2. Add/update the version in `versions.env`
3. Update `get-k8s.sh` to include the tool
4. Add installer tests to `tests/tool-installers.sh` and add new CLI names to `tests/tools-image.sh`
5. Run `bash tests/tool-installers.sh` locally
6. Submit a pull request

Renovate will automatically handle version updates; focus on functionality and compatibility.

## Open Source Acknowledgements

We are deeply thankful to the maintainers, contributors, and communities behind
all the projects linked above, and to the many open-source dependencies that
support them. Your time, care, and willingness to share your work make `k8s-init`
possible and give everyone the opportunity to learn, build, and experiment with
these great tools.

Thank you for making these projects available in the open-source community.
If they help you as much as they help us, please consider contributing code,
documentation, bug reports, or financial support to their communities.

## License

See [LICENSE](./LICENSE) file for details.

