# Copyright 2023-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# Ported from Gentoo (dev-util/bindgen) for the openfyde SDK. Mesa 26's NVK
# (nouveau Vulkan) requires bindgen >= 0.71.1, but ChromeOS ships the
# SDK-locked dev-rust/bindgen-0.63. To avoid disturbing the toolchain bindgen
# (used by other packages), this installs the newer bindgen under a distinct
# name, /usr/bin/bindgen-mesa, which media-libs/mesa-iris points meson at via
# its cross file.
EAPI=7

CRATES=" "
inherit cargo

DESCRIPTION="Automatically generate Rust FFI bindings to C and C++ libraries"
HOMEPAGE="https://rust-lang.github.io/rust-bindgen/"
SRC_URI="https://github.com/rust-lang/rust-${PN}/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz
	https://github.com/gentoo-crate-dist/rust-${PN}/releases/download/v${PV}/rust-${P}-crates.tar.xz
"
S=${WORKDIR}/rust-${P}

LICENSE="BSD"
# Dependent crate licenses
LICENSE+=" Apache-2.0 BSD ISC MIT Unicode-3.0"
SLOT="0"
KEYWORDS="*"

# bindgen loads libclang at runtime; the SDK's sys-devel/llvm provides it.
RDEPEND="sys-devel/llvm:="

# Tests need a network/clang setup we don't provide in the SDK.
RESTRICT="test"

QA_FLAGS_IGNORED="usr/libexec/bindgen-mesa/bindgen"

src_install() {
	cargo_src_install --path "${S}/bindgen-cli"

	# Move the real binary out of the way to avoid colliding with the SDK's
	# dev-rust/bindgen (/usr/bin/bindgen), and expose it as bindgen-mesa.
	exeinto /usr/libexec/bindgen-mesa
	doexe "${ED}/usr/bin/bindgen"
	rm "${ED}/usr/bin/bindgen" || die

	# CrOS's rustc reports its version as "1.90.0-nightly". Meson's
	# rust.bindgen() forwards that verbatim to `bindgen --rust-target`, which
	# only accepts a plain numeric version and errors on the "-nightly"
	# suffix. Wrap bindgen to strip any pre-release suffix from the
	# --rust-target value (handles both "--rust-target X" and
	# "--rust-target=X" forms).
	dodir /usr/bin
	cat > "${ED}/usr/bin/bindgen-mesa" <<-'EOF' || die
		#!/bin/bash
		args=()
		prev=""
		for a in "$@"; do
			if [[ "${prev}" == "--rust-target" ]]; then
				a="${a%%-*}"
			elif [[ "${a}" == --rust-target=* ]]; then
				v="${a#--rust-target=}"
				a="--rust-target=${v%%-*}"
			fi
			args+=("${a}")
			prev="${a}"
		done
		exec /usr/libexec/bindgen-mesa/bindgen "${args[@]}"
	EOF
	fperms 0755 /usr/bin/bindgen-mesa

	einstalldocs
}
