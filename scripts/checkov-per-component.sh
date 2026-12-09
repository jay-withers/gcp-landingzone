#!/usr/bin/env bash
# No --download-external-modules: it costs ~15s a run, so resources inside AVM
# modules go unscanned and checkov warns "Failed to download module".
set -euo pipefail

repo_root=$(git rev-parse --show-toplevel)
tf_dir="$repo_root/terraform"

shopt -s nullglob
component_dirs=("$tf_dir"/*/)
shopt -u nullglob

if [ ${#component_dirs[@]} -eq 0 ]; then
  echo "error: no components found in $tf_dir" >&2
  exit 1
fi

status=0
for dir in "${component_dirs[@]}"; do
  dir="${dir%/}"
  component=$(basename "$dir")

  # terraform/modules/ holds its .tf files one level down.
  shopt -s nullglob
  tf_files=("$dir"/*.tf)
  shopt -u nullglob
  if [ ${#tf_files[@]} -eq 0 ]; then
    continue
  fi

  args=(-d "$dir" --quiet --compact)
  if [[ -f "$dir/terraform.tfvars" ]]; then
    args+=(--var-file "$dir/terraform.tfvars")
  fi

  echo "==> checkov ($component)"
  if ! checkov "${args[@]}"; then
    status=1
  fi
done

exit "$status"
