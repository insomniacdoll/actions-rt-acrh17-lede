#!/usr/bin/env bash
# Run from the LEDE build root after make.
set -euo pipefail
shopt -s nullglob

target=bin/targets/ipq40xx/generic
sysupgrade=("$target"/*-asus_rt-ac42u*-sysupgrade.bin)
if (( ${#sysupgrade[@]} != 1 )) || [[ ! -f "${sysupgrade[0]}" || ! -s "${sysupgrade[0]}" ]]; then
    echo "::error::Expected one nonempty RT-ACRH17 sysupgrade image"
    exit 1
fi

# Enforce the asus_rt-ac42u IMAGE_SIZE on the final file, including metadata.
for image in "$target"/*.{bin,itb,ubi,img,fit,uImage}; do
    limit=$((32 * 1024 * 1024 - 1))
    if [[ "$image" == "${sysupgrade[0]}" ]]; then
        limit=20439364
    fi
    bytes=$(wc -c < "$image")
    echo "$image uses $bytes of $limit bytes"
    if (( bytes == 0 || bytes > limit )); then
        echo "::error::Invalid firmware size for $image (expected 1 to $limit bytes)"
        exit 1
    fi
done

scripts="$(dirname "$0")/scripts"
manifests=("$target"/*-asus_rt-ac42u.manifest)
if (( ${#manifests[@]} != 1 )) || [[ ! -f "${manifests[0]}" || ! -s "${manifests[0]}" ]]; then
    echo "::error::Expected one nonempty RT-ACRH17 manifest"
    exit 1
fi
bash "$scripts/check-packages.sh" manifest "${manifests[0]}" .config

roots=(build_dir/target-*/root-ipq40xx)
if (( ${#roots[@]} != 1 )) || [[ ! -x "${roots[0]}/usr/bin/apk" || -e "${roots[0]}/bin/opkg" ]] ||
   ! grep -Eq '^https?://.*/packages/arm_cortex-a7_neon-vfpv4/[^/]+/packages\.adb$' "${roots[0]}/etc/apk/repositories.d/distfeeds.list"; then
    echo "::error::Expected an APK-only firmware root with RT-ACRH17 repository indexes"
    exit 1
fi
python3 "$scripts/verify-apks.py" "$target" "${roots[0]}"
mkdir -p firmware
find "$target" -maxdepth 1 -type f -exec cp {} firmware/ \;
cp .config firmware/config.full
