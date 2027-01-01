#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 || ( $1 != config && $1 != manifest ) || ! -s $2 || ! -s $3 ]]; then
  echo "Usage: $0 config|manifest FILE PROFILE" >&2
  exit 2
fi

required=(
  apk-openssl openwrt-keyring luci-app-package-manager
  firewall4 nftables-json dnsmasq-full miniupnpd-nftables ipset kmod-ipt-ipset
  kmod-nft-core kmod-nft-fib kmod-nft-nat kmod-nft-nat6 kmod-nft-fullcone
  kmod-nft-offload kmod-nft-socket kmod-nft-tproxy kmod-nft-connlimit
  luci-app-hqos luci-i18n-hqos-zh-cn
  tc-full ip-full conntrack kmod-ifb kmod-sched-core kmod-sched-flower kmod-sched-connmark
)
forbidden=(
  firewall miniupnpd-iptables iptables ip6tables iptables-mod-tproxy kmod-ipt-offload
  luci-app-qos qos-scripts tc-tiny tc-bpf
  opkg apk-mbedtls
)
modules=(
  luci-app-passwall2 luci-app-adguardhome luci-app-smartdns luci-app-zerotier
  xray-core sing-box hysteria v2ray-plugin
)
forbidden+=("${modules[@]}")
# The source profile lists requested apps. The resolved profile also includes dependencies.
while IFS= read -r app; do
  required+=("$app")
done < <(sed -nE 's/^CONFIG_PACKAGE_(luci-app-[[:alnum:]-]+)=y$/\1/p' "$3")

case "$1" in
  config)
    if ! grep -Fxq 'CONFIG_USE_APK=y' "$2" || ! grep -Fxq 'CONFIG_PER_FEED_REPO=y' "$2" ||
       grep -Eq '^CONFIG_PACKAGE_(opkg|apk-mbedtls)=m$' "$2"; then
      echo "::error::Expected APK with separate feed repositories and no opkg or apk-mbedtls modules"
      exit 1
    fi
    for pkg in "${modules[@]}"; do
      grep -Fxq "CONFIG_PACKAGE_$pkg=m" "$2" || { echo "::error::$pkg must be a separate APK"; exit 1; }
    done
    # Preserve requested modules, feeds, PassWall2 features and core build tags.
    settings='^(CONFIG_PACKAGE_.+=m|CONFIG_PACKAGE_luci-app-passwall2_.+=y|(# )?CONFIG_(FEED_[a-zA-Z0-9_-]+|SING_BOX_BUILD_[A-Z0-9_]+|XRAY_CORE_NAIVE)(=y| is not set))$'
    requested=$(grep -E "$settings" "$3")
    while IFS= read -r setting; do
      grep -Fxq "$setting" "$2" || { echo "::error::defconfig did not retain $setting"; exit 1; }
    done <<< "$requested"
    # Feature switches do not appear as packages in the image manifest.
    required+=(dnsmasq_full_nftset dnsmasq_full_ipset luci-app-passwall2_Nftables_Transparent_Proxy)
    forbidden+=(luci-app-passwall2_Iptables_Transparent_Proxy)
    packages=$(sed -n 's/^CONFIG_PACKAGE_\([^=]*\)=y$/\1/p' "$2")
    ;;
  manifest) packages=$(awk '{print $1}' "$2") ;;
esac

failed=0
for pkg in "${required[@]}"; do
  if ! grep -Fxq "$pkg" <<< "$packages"; then
    echo "::error::Missing $pkg in $2"
    failed=1
  fi
done
for pkg in "${forbidden[@]}"; do
  if grep -Fxq "$pkg" <<< "$packages"; then
    echo "::error::Unexpected $pkg in $2"
    failed=1
  fi
done
exit "$failed"
