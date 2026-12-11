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

scripts="$(dirname "$0")/scripts"
manifests=(bin/"$target"/*-asus_rt-ac42u.manifest)
if (( ${#manifests[@]} != 1 )) || [[ ! -s "${manifests[0]}" ]]; then
    echo "Expected one nonempty RT-ACRH17 manifest" >&2
    exit 1
fi
bash "$scripts/check-network.sh" manifest "${manifests[0]}"
python3 "$scripts/verify-ipks.py" "bin/$target"
tar -czhf ipks.tar.gz -C bin packages "$target/packages"
mkdir -p firmware
find "bin/$target" -maxdepth 1 -type f -exec cp {} firmware/ \;
cp .config firmware/config.full
