#!/usr/bin/env bash
# Run from the LEDE build root after make.
set -euo pipefail
shopt -s nullglob

target=targets/ipq40xx/generic
limit=$((32 * 1024 * 1024))
sysupgrade=(bin/"$target"/*asus_rt-ac42u*-sysupgrade.bin)
if (( ${#sysupgrade[@]} == 0 )); then
    echo "Missing RT-ACRH17 sysupgrade image" >&2
    exit 1
fi

for image in bin/"$target"/*.{bin,itb,ubi,img,fit,uImage}; do
    bytes=$(wc -c < "$image")
    echo "$image: $bytes bytes"
    if (( bytes == 0 || bytes >= limit )); then
        echo "Invalid firmware size: expected a nonempty image below 32 MiB" >&2
        exit 1
    fi
done

# Keep both local opkg repositories, including indexes and signatures.
for repo in bin/packages bin/"$target"/packages; do
    if [[ -z $(find -L "$repo" -type f -name '*.ipk' -print -quit) ]]; then
        echo "Missing IPKs in $repo" >&2
        exit 1
    fi
done
tar -czhf ipks.tar.gz -C bin packages "$target/packages"
mkdir -p firmware
find "bin/$target" -maxdepth 1 -type f -exec cp {} firmware/ \;
