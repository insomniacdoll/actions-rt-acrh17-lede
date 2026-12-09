# OpenWrt firmware for the ASUS RT-ACRH17

This repository builds Lean's LEDE for the ASUS RT-ACRH17 using the `asus_rt-ac42u` device profile on `ipq40xx/generic`. Each release pairs a firmware image under 32 MiB with an IPK archive for optional applications, including PassWall2, AdGuard Home, SmartDNS, and ZeroTier. The default LAN address on a fresh configuration is `192.168.88.1`.

## Download a release

For an OpenWrt sysupgrade, choose the `*-sysupgrade.bin` file with `asus_rt-ac42u` in its name. To install optional applications, also download `ipks.tar.gz` from **the same release**. The image and package archive are built together against the same kernel and dependencies. The three most recent published releases are available on the [Releases page](https://github.com/insomniacdoll/actions-rt-acrh17-lede/releases).

## Install PassWall2

1. On an HTTP server the router can reach, extract `ipks.tar.gz` into a directory served by that server. Keep the extracted `packages/` and `targets/` directories together.
2. From that directory on the server, run the commands below to print the opkg feed entries. Replace the example URL with the URL of the directory you just populated.

   ```sh
   base_url=http://192.168.88.2/rt-acrh17
   for index in packages/arm_cortex-a7_neon-vfpv4/*/Packages.gz; do
       dir=${index%/Packages.gz}
       printf 'src/gz acrh17_%s %s/%s\n' "${dir##*/}" "$base_url" "$dir"
   done
   printf 'src/gz acrh17_target %s/targets/ipq40xx/generic/packages\n' "$base_url"
   ```

3. Add the printed lines to `/etc/opkg/customfeeds.conf` on the router. Use the matching release feeds for these packages and their dependencies. Then install PassWall2 on the router.

   ```sh
   opkg update && opkg install luci-app-passwall2
   ```

   opkg installs Xray and sing-box as PassWall2 dependencies. The same feeds provide `luci-app-adguardhome`, `luci-app-smartdns`, and `luci-app-zerotier`.

## Run a build

GitHub Actions is scheduled to build every Saturday at 00:00 UTC (08:00 in Shanghai). To start a build manually, open **Actions → Build OpenWrt → Run workflow** and select `main`. A successful run provides separate `OpenWrt_firmware_*` and `OpenWrt_ipks_*` artifacts. [Build workflow](https://github.com/insomniacdoll/actions-rt-acrh17-lede/actions/workflows/build-openwrt.yml)

Each build fetches the current LEDE `master`, LuCI `openwrt-25.12`, and the configured package feeds, including the official PassWall packages feed on `main`. Before publishing, CI checks the firmware size, verifies the signed package indexes and IPK checksums, and confirms that the indexes include the packages selected as modules.

## Customize a build

| File | Purpose |
| --- | --- |
| [`.config`](.config) | Select the target and packages. Use `=y` for built-in packages and `=m` for separate IPKs. |
| [`feeds.conf.default`](feeds.conf.default) | Set package sources and tracking branches. |
| [`diy-part2.sh`](diy-part2.sh) | Set the default LAN address and declare the runtime dependencies for PassWall2. |
| [`prepare-release.sh`](prepare-release.sh) | Enforce the image size limit and assemble the firmware and IPK archive. |
| [`build-openwrt.yml`](.github/workflows/build-openwrt.yml) | Configure the schedule, package checks, artifacts, and publishing. |

## Credits and license

The firmware is built from [Lean's LEDE](https://github.com/coolsnowwolf/lede). The build automation adapts P3TERX's Actions-OpenWrt template and is distributed under the MIT License. [Original template](https://github.com/P3TERX/Actions-OpenWrt) · [License](LICENSE)
