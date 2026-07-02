#!/bin/bash
# Copyright (c) 2026 The Fyde OS Authors. All rights reserved.
# Distributed under the terms of the BSD license.
#
# Apply the system patches shipped by overlay-fydroid-host.
#
# Layout: a patch's directory (relative to this script) mirrors the path of the
# target git project relative to the CrOS source root, e.g.
#
#   system-patches/chromite/*.patch
#       -> applies to <cros-root>/chromite
#   system-patches/src/third_party/chromiumos-overlay/*.patch
#       -> applies to <cros-root>/src/third_party/chromiumos-overlay
#
# For every *.patch the script:
#   * skips it if it is already applied (reverse-apply check succeeds),
#   * applies it if it applies cleanly,
#   * reports an error otherwise (and leaves the tree untouched for that patch).
#
# In addition, any file shipped under a mirrored ".../licenses/<name>" directory
# is copied into the matching target tree. This installs stock license files
# that upstream CrOS lacks but our packages need (e.g. Unicode-3.0, required by
# the Rust crates that dev-util/bindgen, dev-util/cbindgen and media-libs/mesa-iris
# pull in).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Locate the CrOS source root by walking up until we find the .repo directory.
find_cros_root() {
  local dir="${SCRIPT_DIR}"
  while [[ "${dir}" != "/" ]]; do
    if [[ -d "${dir}/.repo" ]]; then
      echo "${dir}"
      return 0
    fi
    dir="$(dirname "${dir}")"
  done
  return 1
}

CROS_ROOT="$(find_cros_root)" || {
  echo "ERROR: could not locate the CrOS source root (.repo) above ${SCRIPT_DIR}" >&2
  exit 1
}

fail=0
applied=0
skipped=0

# Collect every patch shipped under this directory.
shopt -s nullglob globstar
patches=("${SCRIPT_DIR}"/**/*.patch)
shopt -u nullglob globstar

if [[ ${#patches[@]} -eq 0 ]]; then
  echo "No patches found under ${SCRIPT_DIR}"
  exit 0
fi

for patch in "${patches[@]}"; do
  patch_name="$(basename "${patch}")"
  # The patch directory relative to SCRIPT_DIR is the target path relative
  # to CROS_ROOT.
  rel_dir="$(dirname "${patch#"${SCRIPT_DIR}"/}")"
  target_dir="${CROS_ROOT}/${rel_dir}"

  if [[ ! -d "${target_dir}" ]]; then
    echo "ERROR: [${rel_dir}] target directory not found: ${target_dir}" >&2
    fail=1
    continue
  fi

  if git -C "${target_dir}" apply --reverse --check "${patch}" >/dev/null 2>&1; then
    echo "skip  : ${rel_dir}/${patch_name} (already applied)"
    skipped=$((skipped + 1))
    continue
  fi

  if git -C "${target_dir}" apply --check "${patch}" >/dev/null 2>&1; then
    git -C "${target_dir}" apply "${patch}"
    echo "apply : ${rel_dir}/${patch_name}"
    applied=$((applied + 1))
  else
    echo "ERROR : ${rel_dir}/${patch_name} does not apply cleanly to ${target_dir}" >&2
    fail=1
  fi
done

# Install license files shipped under any ".../licenses/<name>" directory into
# the matching target tree (mirrored the same way as patches).
shopt -s nullglob globstar
license_files=("${SCRIPT_DIR}"/**/licenses/*)
shopt -u nullglob globstar

for lic in "${license_files[@]}"; do
  [[ -f "${lic}" ]] || continue
  lic_name="$(basename "${lic}")"
  rel_dir="$(dirname "${lic#"${SCRIPT_DIR}"/}")"
  target_dir="${CROS_ROOT}/${rel_dir}"

  if [[ ! -d "${target_dir}" ]]; then
    echo "ERROR: [${rel_dir}] target directory not found: ${target_dir}" >&2
    fail=1
    continue
  fi

  if cmp -s "${lic}" "${target_dir}/${lic_name}"; then
    echo "skip  : ${rel_dir}/${lic_name} (already installed)"
    skipped=$((skipped + 1))
  else
    cp "${lic}" "${target_dir}/${lic_name}"
    echo "copy  : ${rel_dir}/${lic_name}"
    applied=$((applied + 1))
  fi
done

echo "----"
echo "applied=${applied} skipped=${skipped}"
exit "${fail}"
