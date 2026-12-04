def state($statuses; $name):
  first($statuses[]? | select(.name == $name) | .state) // {};

def describe:
  if has("terminated") then "exit=" + (.terminated.exitCode | tostring)
  elif has("running") then "Running"
  else .waiting.reason // "Unknown"
  end;

["job", "pod", "worker", "helper", "helper-section", "helper-restartPolicy", "active", "succeeded", "Complete"],
(
  .items as $objects
  | $objects[] | select(.kind == "Job") as $job
  | $objects[]
  | select(.kind == "Pod")
  | select(any(.metadata.ownerReferences[]?;
      .uid == $job.metadata.uid and .kind == "Job" and .controller == true))
  | state(.status.containerStatuses; "worker") as $worker
  | state(.status.initContainerStatuses; "helper") as $init_helper
  | state(.status.containerStatuses; "helper") as $regular_helper
  | [
      $job.metadata.name,
      .status.phase,
      ($worker | describe),
      (if $init_helper == {} then $regular_helper else $init_helper end
       | if has("terminated") then "Terminated" else describe end),
      (if any(.spec.initContainers[]?; .name == "helper") then "initContainers"
       else "containers" end),
      (first((.spec.initContainers[]?, .spec.containers[]?)
        | select(.name == "helper") | .restartPolicy) // "-"),
      ($job.status.active // 0),
      ($job.status.succeeded // 0),
      any($job.status.conditions[]?; .type == "Complete" and .status == "True")
    ]
)
| join(" | ")
