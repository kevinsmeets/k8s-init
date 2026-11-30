#!/bin/bash
set -euo pipefail

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
test_dir="$(mktemp -d "${TMPDIR:-/tmp}/headlamp tests.XXXXXXXXXX")"
trap 'rm -rf -- "$test_dir"' EXIT
export TEST_LOG="$test_dir/commands.log"
export MOCK_FAILURE=""

mkdir -p "$test_dir/bin"
# Executable mocks also cover the installer's exec of kubectl port-forward.
cat > "$test_dir/bin/helm" <<'EOF'
#!/bin/bash
set -euo pipefail
main() {
    printf 'helm %s\n' "$*" >> "$TEST_LOG"
    [[ "$MOCK_FAILURE" != helm ]] || return 1
    [[ "$1" == upgrade && "$2" == --install ]] || return 90
    while [[ $# -gt 0 ]]; do
        if [[ "$1" == --values ]]; then
            [[ -f "$2" ]] || return 91
            break
        fi
        shift
    done
}
main "$@"
EOF

cat > "$test_dir/bin/kubectl" <<'EOF'
#!/bin/bash
set -euo pipefail
main() {
    printf 'kubectl %s\n' "$*" >> "$TEST_LOG"
    case "$*" in
        '-n headlamp create token headlamp-admin --duration=12h')
            [[ "$MOCK_FAILURE" != token ]] || return 1
            echo mock-login-token
            ;;
        '-n headlamp port-forward --address 127.0.0.1 svc/headlamp 8080:80')
            [[ "$MOCK_FAILURE" != port-forward ]] || return 1
            ;;
        *) return 92 ;;
    esac
}
main "$@"
EOF
chmod +x "$test_dir/bin/helm" "$test_dir/bin/kubectl"
export PATH="$test_dir/bin:$PATH"

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
run_installer() { bash "$repo_dir/inits/get-headlamp.sh" "$@" > "$test_dir/output" 2>&1; }

: > "$TEST_LOG"
run_installer --help
[[ ! -s "$TEST_LOG" ]] || fail 'help contacted the cluster'
for arg in --unknown proxy; do
    if run_installer "$arg"; then
        fail "accepted invalid argument: $arg"
    fi
done
if run_installer --port-forward unexpected; then
    fail 'accepted extra arguments'
fi
[[ ! -s "$TEST_LOG" ]] || fail 'invalid arguments changed the cluster'

# Install from another directory, then rerun to reconcile an existing release.
cd "$test_dir"
for attempt in 1 2; do
    : > "$TEST_LOG"
    run_installer || fail "install attempt $attempt failed: $(< "$test_dir/output")"
    grep -q '^helm upgrade --install ' "$TEST_LOG" || fail 'missing release reconciliation'
    grep -q -- '--wait --timeout ' "$TEST_LOG" || fail 'did not wait for readiness'
    grep -q mock-login-token "$test_dir/output" || fail 'missing login token'
    grep -q 'http://localhost:8080' "$test_dir/output" || fail 'missing access URL'
    [[ "$(wc -l < "$TEST_LOG")" == 2 ]] || fail 'default installation started a blocking command'
done

: > "$TEST_LOG"
run_installer --port-forward || fail 'port-forward failed'
[[ "$(tail -n 1 "$TEST_LOG")" == 'kubectl -n headlamp port-forward --address 127.0.0.1 svc/headlamp 8080:80' ]] || fail 'port-forward did not run last'

for MOCK_FAILURE in helm token port-forward; do
    : > "$TEST_LOG"
    if run_installer --port-forward; then
        fail "ignored $MOCK_FAILURE failure"
    fi
    case "$MOCK_FAILURE" in
        helm)
            [[ "$(wc -l < "$TEST_LOG")" == 1 ]] || fail 'continued after Helm failure'
            if grep -q 'Use this token' "$test_dir/output"; then
                fail 'reported success after Helm failure'
            fi
            ;;
        token)
            [[ "$(wc -l < "$TEST_LOG")" == 2 ]] || fail 'forwarded after token failure'
            ;;
    esac
done

echo 'Headlamp installer tests passed without network access or a cluster.'
