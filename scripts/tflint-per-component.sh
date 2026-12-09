#!/usr/bin/env bash
# tflint once per component against its own terraform.tfvars, since it doesn't
# recurse and some rules need concrete variable values. Prune with '.?*', not
# '.*', which matches the find root itself and prunes everything.
set -euo pipefail

repo_root=$(git rev-parse --show-toplevel)
tf_dir="$repo_root/terraform"
tflint_config="$tf_dir/.tflint.hcl"
# sort -u rather than `declare -A`: macOS ships bash 3.2.
# this repo avoid bash-4+ builtins like mapfile for the same reason.
lint_dirs=()
while IFS= read -r dir; do
  lint_dirs+=("$dir")
done < <(find "$tf_dir" -type d -name '.?*' -prune -o -type f -name '*.tf' -print0 |
  xargs -0 -n1 dirname | sort -u)

if [ ${#lint_dirs[@]} -eq 0 ]; then
  echo "error: no directories containing .tf files found under $tf_dir" >&2
  exit 1
fi

tflint --init --chdir="$tf_dir" --config="$tflint_config"

status=0
for dir in "${lint_dirs[@]}"; do
  rel="${dir#"$repo_root"/}"
  args=(--chdir="$dir" --config="$tflint_config")

  if [[ -f "$dir/terraform.tfvars" ]]; then
    args+=(--var-file="terraform.tfvars")
  else
    echo "note: $rel has no terraform.tfvars; linting with unresolved variables"
  fi

  echo "==> tflint ($rel)"
  if ! tflint "${args[@]}"; then
    status=1
  fi
done

exit "$status"
