#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 2 ]]; then
  printf 'Usage: %s NAMESPACE JOB\n' "$0" >&2
  exit 2
fi

namespace="$1"
name="$2"
kube() {
  kubectl --namespace "$namespace" --request-timeout 10s "$@"
}

job="$(kube get "job/$name" -o json)"
uid="$(jq -er '.metadata.uid' <<< "$job")"
pods="$(
  kube get pods -l "batch.kubernetes.io/job-name=$name" -o json |
    jq -c --arg uid "$uid" '
      [.items[]
        | select(any(.metadata.ownerReferences[]?;
            .uid == $uid and .kind == "Job" and .controller == true))
        | {
            pod: .metadata.name,
            uid: .metadata.uid,
            phase: .status.phase,
            deletionTimestamp: .metadata.deletionTimestamp,
            restartPolicy: .spec.restartPolicy,
            containers: [.spec.containers[]? | {name, restartPolicy, restartPolicyRules}],
            initContainers: [.spec.initContainers[]? | {name, restartPolicy}],
            containerStatuses: (.status.containerStatuses // []),
            initContainerStatuses: (.status.initContainerStatuses // [])
          }]
    '
)"
jq --argjson pods "$pods" '
  {job: .metadata.name, uid: .metadata.uid, status, pods: $pods}
' <<< "$job"
