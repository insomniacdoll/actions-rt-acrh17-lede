# LEDE for ASUS RT-ACRH17

GitHub Actions builds [Lean's LEDE](https://github.com/coolsnowwolf/lede) from `master` every Saturday at 00:00 UTC (08:00 in Shanghai). The RT-ACRH17 uses the `asus_rt-ac42u` device profile on `ipq40xx/generic`. The default LAN address is `192.168.88.1`.

## Build outputs

Each successful build produces `OpenWrt_firmware_*` and `OpenWrt_apks_*` artifacts. The workflow keeps the three latest [GitHub Releases](https://github.com/insomniacdoll/actions-rt-acrh17-lede/releases). **Use firmware and APK repositories from the same release.** Each build embeds its own repository public key.

| File | Purpose |
| --- | --- |
| `*asus_rt-ac42u*-sysupgrade.bin` | Upgrade a compatible OpenWrt installation on the RT-ACRH17. |
| `apks.tar.gz` | APK repositories with signed indexes, optional apps, dependencies, kernel modules and an index path list (`repositories.txt`). |
| `config.full` | Resolved build settings. |
| `*.manifest` | Packages included in the firmware. |

The final squashfs sysupgrade image, including metadata, must fit the [LEDE device limit](https://github.com/coolsnowwolf/lede/blob/master/target/linux/ipq40xx/image/generic.mk) of **20,439,364 bytes**. Other images must be smaller than 32 MiB.

## Copy and customize

1. Fork the repository or copy all files, including `.config`, `.github/`, `scripts/` and `patches/`. Enable GitHub Actions.
2. Edit [`.config`](.config). Use `=y` for built-in packages and `=m` for separate APKs. Review the [package checks](scripts/check-packages.sh) and the [firmware limits](prepare-release.sh).
3. Adjust the [package feeds](feeds.conf.default), [LAN address](diy-part2.sh) or [build schedule](.github/workflows/build-openwrt.yml).
4. Commit your changes to the default branch. Select **Actions → Build OpenWrt → Run workflow**.

## Main packages

- **Administration** — LuCI with Simplified Chinese translations, Argon, file transfer, CPU frequency control, system statistics and Wake-on-LAN.
- **Networking** — firewall4, nftables, dnsmasq-full, UPnP, nlbwmon and HQoS. HQoS uses the CPU backend and starts disabled.
- **Optional APKs** — PassWall2, Xray, sing-box, Hysteria, AdGuard Home, SmartDNS and ZeroTier.

## Installing optional packages

This firmware uses `apk-openssl`. Reinstall any extra packages from compatible APK repositories when migrating from opkg. FileTransfer installs local `.apk` files. LEDE allows local packages without a trusted signature, so use files from trusted sources only.

Extract `apks.tar.gz` on a web server reachable by the router. Keep the directory structure intact. The included `repositories.txt` lists every signed `packages.adb` index, including `targets/ipq40xx/generic/packages/packages.adb` for the matching kernel modules.

On the router, set `base` to the extracted directory URL without a trailing slash. The following commands replace only this project's feed list and install PassWall2 with its Xray and sing-box dependencies.

```sh
base='https://example.org/acrh17'
wget -O /tmp/acrh17-repositories.txt "$base/repositories.txt" &&
  sed "s|^|$base/|" /tmp/acrh17-repositories.txt > /etc/apk/repositories.d/acrh17.list &&
  apk --repositories-file /etc/apk/repositories.d/acrh17.list --no-cache add luci-app-passwall2
```

After a firmware upgrade, refresh the list from the matching release. The [repository check](scripts/verify-apks.py) verifies index signatures and package contents and simulates installing PassWall2 offline before publication.

## Licence

The build scripts are based on [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) and use the [MIT Licence](LICENSE). LEDE and its packages retain their respective licences.
