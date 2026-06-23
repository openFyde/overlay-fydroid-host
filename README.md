# overlay-fydroid-host

A Portage overlay that provides **additional packages and tooling for the
Chromium OS / FydeOS SDK build host** (the cros_sdk chroot). It extends the
upstream `overlay-amd64-host` (the standard SDK host overlay) with packages
that FydeOS needs available inside the SDK but that the stock SDK either does
not ship or actively masks.

This is a **host** overlay — its packages are installed into the SDK chroot
itself, not into a board sysroot or the final OS image.

## Layout configuration

`metadata/layout.conf` defines the overlay:

```
repo-name = fydroid-host
masters   = portage-stable toolchains chromiumos eclass-overlay amd64-host
```

Inheriting from `amd64-host` (the SDK host overlay) means this overlay layers
on top of the standard SDK host profile.

`profiles/base/parent` points the profile at `amd64-host:base`, so the
FydeOS host profile is the SDK host profile plus the additions below.

## What it provides

### SELinux host tooling

FydeOS builds Android-style SELinux policy, which requires the SELinux
userland compilers on the build host. These are not part of the stock SDK:

| Package | Purpose |
| --- | --- |
| `sys-apps/checkpolicy` | SELinux policy compiler |
| `sys-apps/secilc` | SELinux Common Intermediate Language (CIL) compiler |
| `sys-libs/libsepol` | SELinux binary policy representation library |
| `virtual/update-selinux-tools` | Meta-package pulling in `checkpolicy` + `secilc` |

Notable patches:
- `sys-apps/secilc` — `secilc-2.7-add-ability-to-redeclare-types-attributes.patch`
- `sys-libs/libsepol` — `libsepol-3.0-android-netlink-route.patch` (Android compatibility)

`OWNERS` files in these packages reference
`chromiumos/platform2:/sepolicy/OWNERS`.

### Patch / build helper tools

| Package | Purpose |
| --- | --- |
| `dev-util/quilt` | Patch-stack manager (used for managing source patches) |
| `dev-util/diffstat` | Display a histogram of diff changes |
| `sys-apps/ed` | The classic line editor (a `quilt` dependency / scripting helper) |

### Crypto / misc

| Package | Purpose |
| --- | --- |
| `dev-libs/libsodium` | Portable fork of NaCl, a higher-level cryptographic library |

### Unmasking `vim` in the SDK

The stock SDK masks `app-editors/vim` and `app-editors/vim-core`.
`profiles/base/package.unmask` re-enables them so `vim` is available inside the
FydeOS SDK chroot.

## Installing the packages into the SDK

Once `repo sync` has completed, enter the CrOS SDK environment and emerge the
packages you need:

```
# Update the SELinux build tools (checkpolicy, secilc, libsepol).
sudo emerge update-selinux-tools

# Install vim.
sudo emerge app-editors/vim
```

## `system-patches/`

This directory holds patches that must be applied to **other** trees (outside
this overlay) to wire it into the SDK build. They are not Portage ebuild
patches — they patch the SDK source itself.

Each patch's directory **mirrors the path of the target git project relative to
the CrOS source root**, so the target is unambiguous:

| Patch | Target project |
| --- | --- |
| `src/third_party/chromiumos-overlay/001-unmask-vim-and-insert-fydroid-host-as-sdk.patch` | `<cros-root>/src/third_party/chromiumos-overlay` |
| `chromite/001-add-termina-dlc-force-build-ebuild-with-bashrc.patch` | `<cros-root>/chromite` |

- **`…/chromiumos-overlay/001-unmask-vim-and-insert-fydroid-host-as-sdk.patch`**
  - Adds `overlay-fydroid-host` to `PORTDIR_OVERLAY` in
    `chromeos/config/make.conf.amd64-host` so the SDK build picks it up.
  - Un-masks `app-editors/vim` / `app-editors/vim-core` in
    `profiles/targets/sdk/package.mask`.

- **`chromite/001-add-termina-dlc-force-build-ebuild-with-bashrc.patch`**
  - Adds `termina-dlc` / `termina-tools-dlc` to the chromite DLC factory-install
    allowlist (`lib/dlc_allowlist.py`).
  - Teaches `service/sysroot.py` to scan board overlays for `.bashrc` files and
    add those (patched) packages to `--usepkg-exclude`, forcing them to build
    from source instead of using prebuilt binary packages.

### Applying the system patches

Use `system-patches/apply-patches.sh` to apply every patch above. Run it from
**outside** the SDK chroot, on the host, before building the SDK:

```
./src/overlays/overlay-fydroid-host/system-patches/apply-patches.sh
```

The script:

- locates the CrOS source root by walking up to the `.repo` directory, so it
  can be invoked from any working directory;
- derives each target from the patch's sub-directory (no hard-coded paths), then
  for every `*.patch`:
  - **skips** it if it is already applied (a reverse-apply check succeeds),
  - **applies** it if it applies cleanly,
  - **errors** otherwise, leaving that target untouched.

It is idempotent — safe to re-run — and exits non-zero if any patch fails to
apply, making it suitable for a build/setup step. Example output:

```
skip  : chromite/001-add-termina-dlc-force-build-ebuild-with-bashrc.patch (already applied)
apply : src/third_party/chromiumos-overlay/001-unmask-vim-and-insert-fydroid-host-as-sdk.patch
----
applied=1 skipped=1
```

## Directory structure

```
overlay-fydroid-host/
├── metadata/layout.conf            # overlay definition (repo-name, masters)
├── profiles/base/
│   ├── parent                      # inherits amd64-host:base
│   └── package.unmask              # un-masks vim / vim-core
├── dev-libs/libsodium/
├── dev-util/diffstat/
├── dev-util/quilt/
├── sys-apps/checkpolicy/
├── sys-apps/ed/
├── sys-apps/secilc/
├── sys-libs/libsepol/
├── virtual/update-selinux-tools/   # meta-package: SELinux host tools
└── system-patches/                 # patches applied to chromite & chromiumos-overlay
    ├── apply-patches.sh            # check-and-apply driver (idempotent)
    ├── chromite/
    └── src/third_party/chromiumos-overlay/
```

## Adding a package

1. Create the `category/package/` directory with the ebuild(s), `Manifest`,
   and `metadata.xml` (mirror an existing package such as `sys-apps/checkpolicy`).
2. If the package is masked by the stock SDK, add it to
   `profiles/base/package.unmask`.
3. Regenerate the manifest from inside the SDK:
   ```
   ebuild category/package/package-<ver>.ebuild manifest
   ```
