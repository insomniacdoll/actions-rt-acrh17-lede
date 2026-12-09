#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#

set -euo pipefail

config_generate=package/base-files/files/bin/config_generate
sed -i '/^[[:space:]]*lan) ipad=/s/"192\.168\.1\.1"/"192.168.88.1"/' "$config_generate"
grep -Fq 'lan) ipad=${ipaddr:-"192.168.88.1"}' "$config_generate" || {
    echo "Could not set the LAN default in $config_generate" >&2
    exit 1
}

# The profile ships both cores as modules. opkg must install them with the UI.
passwall_makefile=package/feeds/luci/luci-app-passwall2/Makefile
runtime_deps='LUCI_DEPENDS += +xray-core +sing-box'
if ! grep -Fxq "$runtime_deps" "$passwall_makefile"; then
    sed -i "/^include .*luci\\.mk$/i $runtime_deps" "$passwall_makefile"
    grep -Fxq "$runtime_deps" "$passwall_makefile" || {
        echo "Could not add PassWall2 runtime dependencies in $passwall_makefile" >&2
        exit 1
    }
fi

# Add Debian Snapshot as a fallback for the 1.8.10 tarball with the same PKG_HASH.
erofs_makefile=tools/erofs-utils/Makefile
test -r "$erofs_makefile" || { echo "Missing $erofs_makefile" >&2; exit 1; }
if grep -Eq '^PKG_VERSION[[:space:]]*:?=[[:space:]]*1\.8\.10[[:space:]]*$' "$erofs_makefile"; then
    sed -i '/^PKG_SOURCE_URL=https:\/\/git\.kernel\.org\/pub\/scm\/linux\/kernel\/git\/xiang\/erofs-utils\.git\/snapshot\/$/ {
        s|$| https://snapshot.debian.org/archive/debian/20250801T142337Z/pool/main/e/erofs-utils|
        a\
PKG_SOURCE_URL_FILE:=erofs-utils_1.8.10.orig.tar.gz
    }' "$erofs_makefile"
    if ! grep -Fq ' https://snapshot.debian.org/archive/debian/20250801T142337Z/pool/main/e/erofs-utils' "$erofs_makefile" ||
       ! grep -Fxq 'PKG_SOURCE_URL_FILE:=erofs-utils_1.8.10.orig.tar.gz' "$erofs_makefile"; then
        echo "Could not configure the erofs-utils 1.8.10 fallback in $erofs_makefile" >&2
        exit 1
    fi
fi
