# LEDE for ASUS RT-ACRH17

GitHub Actions builds [Lean's LEDE](https://github.com/coolsnowwolf/lede) from `master` every Saturday at 00:00 UTC (08:00 in Shanghai). The RT-ACRH17 uses the `asus_rt-ac42u` device profile on `ipq40xx/generic`. The default LAN address is `192.168.88.1`.

## Build outputs

Each successful build produces `OpenWrt_firmware_*` and `OpenWrt_ipks_*` artifacts. The workflow keeps the three latest [GitHub Releases](https://github.com/insomniacdoll/actions-rt-acrh17-lede/releases). **Use firmware and IPKs from the same release.**

| File | Purpose |
| --- | --- |
| `*asus_rt-ac42u*-sysupgrade.bin` | Upgrade a compatible OpenWrt installation on the RT-ACRH17. |
| `ipks.tar.gz` | Signed opkg repositories with optional apps, dependencies and kernel modules. |
| `config.full` | Resolved build settings. |
| `*.manifest` | Packages included in the firmware. |

## Copy and customize

1. Fork the repository or copy all files, including `.config` and `.github/`. Enable GitHub Actions.
2. Edit [`.config`](.config). Use `=y` for built-in packages and `=m` for separate IPKs. Keep images below [32 MiB](prepare-release.sh) and review the [network package checks](scripts/check-network.sh).
3. Adjust the [package feeds](feeds.conf.default), [LAN address](diy-part2.sh) or [build schedule](.github/workflows/build-openwrt.yml).
4. Commit your changes to the default branch. Select **Actions → Build OpenWrt → Run workflow**.

## Main packages

- **Administration** — LuCI with Simplified Chinese translations, Argon, file transfer, CPU frequency control, system statistics and Wake-on-LAN.
- **Networking** — firewall4, nftables, dnsmasq-full, UPnP, nlbwmon and HQoS. HQoS uses the CPU backend and starts disabled.
- **Optional IPKs** — PassWall2, Xray, sing-box, Hysteria, AdGuard Home, SmartDNS and ZeroTier.

Serve the extracted IPK archive over HTTP. Add each directory containing `Packages.gz` as an opkg feed, including `targets/ipq40xx/generic/packages/`. Installing `luci-app-passwall2` also installs Xray and sing-box.

## Licence

The build scripts are based on [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) and use the [MIT Licence](LICENSE). LEDE and its packages retain their respective licences.
