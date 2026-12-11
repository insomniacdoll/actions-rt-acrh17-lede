# OpenWrt firmware for the ASUS RT-ACRH17

This repository builds Lean's LEDE for the ASUS RT-ACRH17 using the `asus_rt-ac42u` device profile on `ipq40xx/generic`. Each release pairs a firmware image under 32 MiB with an IPK archive for optional applications, including PassWall2, AdGuard Home, SmartDNS, and ZeroTier. The default LAN address on a fresh configuration is `192.168.88.1`.

The image includes firewall4, nftables, and HQoS for per-device limits. HQoS starts disabled and uses the CPU backend on IPQ40xx. The optional PassWall2 IPK uses the nftables transparent proxy backend. On upgrades with saved settings, check that PassWall2 prefers nftables and recreate any legacy QoS limits in HQoS.

## Download a release

For an OpenWrt sysupgrade, choose the `*-sysupgrade.bin` file with `asus_rt-ac42u` in its name. To install optional applications, also download `ipks.tar.gz` from **the same release**. The image and package archive are built together against the same kernel and dependencies. The three most recent published releases are available on the [Releases page](https://github.com/insomniacdoll/actions-rt-acrh17-lede/releases).

## Install packages from `ipks.tar.gz`

The archive contains indexed package repositories. Serve them from a computer on your LAN so `opkg` can download each application and its dependencies. If you already have a single IPK and its dependencies are installed, see [Install a single IPK](#install-a-single-ipk).

The examples use a Mac with Python 3 at `192.168.88.2` and a router at `192.168.88.1`. Substitute your actual LAN addresses throughout. On macOS, run `ipconfig getifaddr en0` to check the Mac's address. If that returns nothing, run `route -n get 192.168.88.1 | grep interface` and use the reported interface in place of `en0`.

### 1. Extract the archive on the Mac

Download the matching `ipks.tar.gz` to `~/Downloads`. Use a fresh directory for each build so files from different releases cannot mix.

```sh
mkdir -p ~/openwrt-ipks
cd ~/openwrt-ipks
workdir=$(mktemp -d release.XXXXXXXX)
cd "$workdir"
tar -xzf ~/Downloads/ipks.tar.gz
find packages targets -name Packages.gz
```

Check for indexes under both `packages/arm_cortex-a7_neon-vfpv4/` and `targets/ipq40xx/generic/packages/`. Keep the directory structure, indexes, signatures, and IPKs together.

### 2. Generate the feed list and start the HTTP server on the Mac

In the same terminal, generate one entry per architecture feed and one for the target packages, including kernel modules.

```sh
mac_ip=192.168.88.2
base_url="http://$mac_ip:8000"
{
    for index in packages/arm_cortex-a7_neon-vfpv4/*/Packages.gz; do
        dir=${index%/Packages.gz}
        printf 'src/gz acrh17_%s %s/%s\n' "${dir##*/}" "$base_url" "$dir"
    done
    printf 'src/gz acrh17_target %s/targets/ipq40xx/generic/packages\n' "$base_url"
} > acrh17.conf
cat acrh17.conf
python3 -m http.server 8000 --bind "$mac_ip"
```

Leave this terminal open until installation finishes. If macOS prompts you, allow incoming connections to Python on your trusted LAN.

### 3. Connect to the router and check storage

Open a second terminal on the Mac and log in with the router's administrator password.

```sh
ssh root@192.168.88.1
```

Run the remaining commands through step 6 **on the router**.

```sh
cat /etc/openwrt_release
uname -r
opkg print-architecture
df -h /overlay /tmp
```

Check that `arm_cortex-a7_neon-vfpv4` is listed. The router needs space in `/tmp` for downloads and in `/overlay` for installed files. Install large applications one at a time and recheck free space between installs.

### 4. Configure the release feeds on the router

Download the feed list and compare it with the output on the Mac. Check existing feeds for other builds.

```sh
wget -O /tmp/acrh17.conf http://192.168.88.2:8000/acrh17.conf
cat /tmp/acrh17.conf
grep -h '^src' /etc/opkg.conf /etc/opkg/*.conf
```

Proceed only if the downloaded entries match. Temporarily comment out any feeds from other builds by adding `#` at the start of those lines. Record which lines you changed so you can restore them later. If `/etc/opkg/acrh17.conf` already exists, back it up before continuing.

```sh
cp /tmp/acrh17.conf /etc/opkg/acrh17.conf && opkg update
```

Check that the release indexes download successfully and signature checks pass. Resolve any errors before installing packages.

### 5. Install and verify applications on the router

Run only the commands for the applications you want. PassWall2 pulls in both Xray and sing-box automatically.

```sh
# PassWall2 with Simplified Chinese translations
opkg install luci-app-passwall2 luci-i18n-passwall2-zh-cn

# AdGuard Home
opkg install luci-app-adguardhome adguardhome

# SmartDNS with Simplified Chinese translations
opkg install luci-app-smartdns luci-i18n-smartdns-zh-cn smartdns

# ZeroTier with Simplified Chinese translations
opkg install luci-app-zerotier luci-i18n-zerotier-zh-cn zerotier
```

For other packages, search the indexes by name, for example with `opkg list | grep hysteria`, then run `opkg install hysteria`.

Check the installed packages and remaining space.

```sh
opkg list-installed | grep -E 'passwall2|xray-core|sing-box|adguardhome|smartdns|zerotier'
df -h /overlay
```

For PassWall2, run `xray version` and `sing-box version` to verify both executables. Sign back in to [LuCI](http://192.168.88.1/) and open **Services** to configure and enable each application. If a menu entry is missing, clear the LuCI menu cache and restart the web services, then reload the page.

```sh
rm -f /tmp/luci-indexcache
/etc/init.d/rpcd restart
/etc/init.d/uhttpd restart
```

### 6. Remove the temporary feeds and stop the server

On the router, remove the feed file you created. This leaves installed packages in place.

```sh
rm -f /etc/opkg/acrh17.conf /tmp/acrh17.conf
```

Restore any previous `acrh17.conf` and uncomment only the feed lines you disabled in step 4. On the Mac, press **Ctrl+C** in the server terminal. Keep the matching archive for future installations.

### Install a single IPK

Use this shortcut when the dependencies are already installed or available from matching feeds. On the Mac, run `find . -name '*.ipk'` from the extracted directory. Replace the example path below with the exact file you want.

```sh
scp -O ./path/to/package.ipk root@192.168.88.1:/tmp/acrh17-package.ipk
ssh root@192.168.88.1
```

On the router, install the file and remove the temporary copy after a successful installation.

```sh
opkg install /tmp/acrh17-package.ipk && rm -f /tmp/acrh17-package.ipk
```

### Troubleshooting

| Symptom | What to check |
| --- | --- |
| Connection refused or timed out | Check the Mac's LAN address, port 8000, firewall, and running HTTP server. For HTTP 404, start the server in the directory containing `packages/` and `targets/`. |
| Unknown package or missing dependencies | Check that all architecture feeds and the target feed appear in `acrh17.conf`, then rerun `opkg update`. |
| Signature check failed | Confirm the firmware and archive came from the same build. Download and extract the archive again if needed. Keep signature verification enabled. |
| Incompatible architecture or kernel dependency error | Check `opkg print-architecture` and use the archive built with the running firmware. Do not bypass dependency checks with `--force-depends`. |
| No space left on device | Check `df -h /overlay /tmp` and free space on the affected filesystem before retrying. |

## Run a build

GitHub Actions is scheduled to build every Saturday at 00:00 UTC (08:00 in Shanghai). To start a build manually, open **Actions → Build OpenWrt → Run workflow** and select `main`. A successful run provides separate `OpenWrt_firmware_*` and `OpenWrt_ipks_*` artifacts. [Build workflow](https://github.com/insomniacdoll/actions-rt-acrh17-lede/actions/workflows/build-openwrt.yml)

Each build fetches the current LEDE `master`, LuCI `openwrt-25.12`, and the configured package feeds, including the official PassWall packages feed on `main`. Each release includes the resolved `config.full`. Before publishing, CI checks the firewall and HQoS packages in the configuration and firmware manifest, enforces the image size limit, verifies the signed package indexes and IPK checksums, and confirms that the indexes include the packages selected as modules.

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
