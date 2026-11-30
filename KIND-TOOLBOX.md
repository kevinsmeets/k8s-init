# Run a KinD cluster from the toolbox image

This walkthrough creates a control plane and a worker without installing KinD or kubectl on your host. It uses two kinds of toolbox containers: one runs `kind` to manage the nodes, and the other runs clients such as `kubectl`, Helm and k9s. **Only the first needs the Docker socket.** Neither mounts or changes your host kubeconfig.

```mermaid
flowchart LR
    M["Management toolbox: kind"] -->|Docker socket| D["Host Docker engine"]
    subgraph K["Docker network: kind"]
        C["Client toolbox: kubectl, Helm, k9s"]
        P["Control-plane container"]
        W["Worker container"]
        C -->|Kubernetes API on port 6443| P
    end
    D -->|creates| P
    D -->|creates| W
```

The nodes are **sibling containers** on the host engine, not containers inside the toolbox. Exiting a toolbox does not stop the cluster.

## 1. Prepare the host shell

Run all blocks in the **same Bash terminal** on Linux, inside WSL2, or on macOS with Docker Desktop running Linux containers. `docker info` should work without `sudo`. On Apple Silicon use a multi-platform release and let Docker select `linux/arm64`; remove any `DOCKER_DEFAULT_PLATFORM=linux/amd64` override. On WSL2, enable Docker Desktop integration for your distribution. No repository checkout is needed.

```bash
image=ghcr.io/kevinsmeets/k8s-tools:latest
cluster="toolbox-$(date +%s)-$RANDOM"
volume="$cluster-home"

docker pull "$image"
socket_mount=type=bind,src=/var/run/docker.sock,dst=/var/run/docker.sock
socket_gid=$(docker run --rm --mount "$socket_mount" "$image" \
  sh -ec 'test -S /var/run/docker.sock && stat -Lc %g /var/run/docker.sock')
docker volume create "$volume"

kindctl() {
  docker run --rm -i \
    --group-add "$socket_gid" \
    --mount "$socket_mount" \
    --mount "type=volume,src=$volume,dst=/home/tools" \
    "$image" kind "$@"
}
```

The socket probe must return a numeric GID before you continue. It uses Linux `stat` **inside the image**, not macOS `stat`: what matters is the socket path and group as seen by Docker's Linux engine. If the mount fails, check your Docker context and Docker Desktop's socket-mount settings; if the engine exposes a different bind source, change only `src=` and repeat the probe. The extra group allows the image's non-root user to open the socket without changing host permissions. **Socket access grants control of the host Docker engine**: use a trusted image, and don't pass the socket to ordinary Kubernetes clients. The dedicated volume keeps KinD's kubeconfig between `--rm` invocations.

## 2. Create the cluster and export the *internal* kubeconfig

```bash
kindctl create cluster --name "$cluster" --wait 2m --config=- <<'YAML'
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
  - role: control-plane
  - role: worker
YAML

kindctl export kubeconfig --name "$cluster" --internal
```

This is the same topology as [the repository's two-node configuration](./kind/two-node-cluster.yaml). The first command writes a **host-facing** kubeconfig, normally pointing at `127.0.0.1` and a published port. Inside a client container that address means **the client itself**. The second command updates the volume's kubeconfig to use `https://<cluster>-control-plane:6443` instead. Docker can resolve that name on the `kind` network.

```mermaid
sequenceDiagram
    participant M as Management toolbox
    participant V as Kubeconfig volume
    participant C as Client toolbox
    participant A as KinD API server
    M->>V: Create cluster and write host-facing endpoint
    M->>V: Export internal endpoint and cluster credentials
    C->>V: Read kubeconfig from read-only mount
    C->>A: Connect over the kind network using node DNS
    A-->>C: Return live cluster data
```

## 3. Use kubectl, Helm and k9s without the socket

```bash
toolbox() {
  docker run --rm -it --network kind \
    --mount "type=volume,src=$volume,dst=/kind-home,readonly" \
    -e KUBECONFIG=/kind-home/.kube/config \
    "$image" "$@"
}

toolbox kubectl config current-context
toolbox kubectl wait --for=condition=Ready nodes --all --timeout=2m
toolbox kubectl get nodes
toolbox helm list --all-namespaces
```

Expect the context `kind-<cluster>` and two `Ready` nodes. An empty Helm list is normal on a new cluster. To see the same nodes in k9s:

```bash
toolbox k9s --readonly --command nodes
```

Type `:q` and press Enter to return to Bash. The read-only mount protects the **file**, not the cluster: clients still have the permissions in the kubeconfig. Treat the volume as a cluster-admin credential.

## 4. Clean up

```bash
kindctl delete cluster --name "$cluster"
docker volume rm "$volume"
```

This removes the named cluster and its saved credentials. Don't remove the shared `kind` network; other clusters may be using it.

## If it doesn't connect

| Symptom | What to check |
|---|---|
| `Cannot connect to the Docker daemon` or socket `permission denied` during creation | Run `docker info` in the host terminal. Check that the local socket exists and use `kindctl` with its socket mount and numeric `--group-add`; don't make the socket world-writable. |
| `kubectl` or k9s tries `127.0.0.1` | Run the `kindctl export kubeconfig ... --internal` step again. Check the endpoint with `toolbox kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}'`. |
| The control-plane name does not resolve | Run the client with `--network kind` on the same Docker engine that created the nodes. An internal kubeconfig is for that network, not the host shell. |
| `kubens` or a context switch reports a read-only file | This client intentionally mounts the kubeconfig read-only. Use an explicit namespace or context, e.g. `toolbox kubectl -n kube-system get pods`, instead of changing the file. |
