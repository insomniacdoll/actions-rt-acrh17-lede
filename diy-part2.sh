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

# Modify default IP
sed -i 's/192.168.1.1/192.168.88.1/g' package/base-files/files/bin/config_generate

# Add Debian Snapshot as a fallback for the 1.8.10 tarball with the same PKG_HASH.
erofs_makefile=tools/erofs-utils/Makefile
if grep -Eq '^PKG_VERSION[[:space:]]*:?=[[:space:]]*1\.8\.10[[:space:]]*$' "$erofs_makefile"; then
    sed -i '/^PKG_SOURCE_URL=https:\/\/git\.kernel\.org\/pub\/scm\/linux\/kernel\/git\/xiang\/erofs-utils\.git\/snapshot\/$/ {
        s|$| https://snapshot.debian.org/archive/debian/20250801T142337Z/pool/main/e/erofs-utils|
        a\
PKG_SOURCE_URL_FILE:=erofs-utils_1.8.10.orig.tar.gz
    }' "$erofs_makefile" || exit 1
fi
