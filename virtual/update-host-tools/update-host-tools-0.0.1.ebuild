# Copyright (c) 2018 The Fyde OS Authors. All rights reserved.
# Distributed under the terms of the BSD

EAPI="7"

DESCRIPTION="Meta-package pulling in the FydeOS SDK host build tools"
HOMEPAGE="http://fydeos.com"

LICENSE="BSD-Google"
SLOT="0"
KEYWORDS="*"
IUSE=""

RDEPEND="
  sys-apps/checkpolicy
  sys-apps/secilc
  dev-util/mesa_clc
  dev-util/cbindgen
  dev-util/bindgen
  >=dev-build/meson-1.7.0
"

DEPEND="${RDEPEND}"

S=${FILESDIR}
