#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")"

work="$(mktemp -d)"
cluster="job-sidecar-$RANDOM-$$"
config="$work/kubeconfig"
export KUBECONFIG="$config"
created=0
cleanup() {
  if (( created )) && ! kind delete cluster --name "$cluster" --kubeconfig "$config" >&2; then
    printf 'Could not delete cluster %s. Kubeconfig: %s\n' "$cluster" "$config" >&2
    exit 1
  fi
  rm -f -- "$config" "$work/report.txt" "$work/objects.json"
  rmdir -- "$work"
}
trap cleanup EXIT

kind create cluster --name "$cluster" --kubeconfig "$config" --wait 120s \
  --image kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5 >&2
created=1

kube() {
  kubectl --kubeconfig "$config" --namespace default --request-timeout 10s "$@"
}

kube version -o json | jq -r '"Kubernetes server: " + .serverVersion.gitVersion' >&2
kube apply -f jobs.yaml >&2
kube wait --for=condition=complete job/native-helper --timeout=90s >&2

deadline=$((SECONDS + 45))
while :; do
  kube get job,pod -l demo=job-sidecar -o json > "$work/objects.json"
  jq '.items |= sort_by(.metadata.name)' "$work/objects.json" \
    | jq -r -f report.jq > "$work/report.txt"
  if cmp -s expected.txt "$work/report.txt"; then
    break
  fi
  if (( SECONDS >= deadline )); then
    diff -u expected.txt "$work/report.txt" >&2
    exit 1
  fi
  sleep 1
done

[[ "$(kube logs job/regular-helper -c worker)" == "export-finished" ]]
[[ "$(kube logs job/native-helper -c worker)" == "export-finished" ]]
[[ "$(kube logs job/waiting-worker -c worker)" == "waiting-for-upstream" ]]
cat "$work/report.txt"
