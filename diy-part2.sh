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

# The ARM overview otherwise hides IPv6 status on nftables-only images.
overview=package/lean/autocore/files/arm/index.htm
if [ -f "$overview" ]; then
    sed -i 's|fs.access("/usr/sbin/ip6tables")|fs.access("/proc/net/if_inet6")|g' "$overview"
fi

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
