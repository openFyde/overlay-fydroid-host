# Copyright 2022-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# Ported from Gentoo (dev-util/cbindgen-0.29.4) and downgraded to EAPI 7 for
# ChromeOS. cbindgen >= 0.28 is required to build Mesa 26's NVK (nouveau
# Vulkan) driver, which generates C bindings for its Rust (NAK) compiler.
EAPI=7

inherit cargo

DESCRIPTION="A tool for generating C bindings to Rust code"
HOMEPAGE="https://github.com/mozilla/cbindgen/"
SRC_URI="https://github.com/mozilla/cbindgen/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"
SRC_URI+=" https://github.com/gentoo-crate-dist/cbindgen/releases/download/v${PV}/${P}-crates.tar.xz"

LICENSE="MPL-2.0"
# Dependent crate licenses
LICENSE+="
	MIT Unicode-3.0
	|| ( Apache-2.0 Boost-1.0 )
"
SLOT="0"
KEYWORDS="*"

# Needs debugging enabled and lots of other problems.
# https://github.com/mozilla/cbindgen/issues?q=is%3Aissue+is%3Aopen+test
RESTRICT="test"

QA_FLAGS_IGNORED="usr/bin/cbindgen"
