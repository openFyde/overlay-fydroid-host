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

## `system-patches/`

This directory holds patches that must be applied to **other** trees (outside
this overlay) to wire it into the SDK build. They are not Portage ebuild
patches — they patch the SDK source itself.

- **`chromiumos-overlay/001-unmask-vim-and-insert-fydroid-host-as-sdk.patch`**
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
└── system-patches/                 # patches applied to chromiumos-overlay & chromite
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
