#!/bin/bash
# Build-time ikconfig "view" filter for TB320FC.
# /proc/config.gz must show the real 5.10.233 build .config (so the header matches
# the kernel banner and newly enabled features are visible), while root markers
# (KSU/SUSFS/BORE/KPM) must not be greppable. Only the IKCONFIG blob is affected:
# the build proper keeps using .config untouched.
# Called from POST_DEFCONFIG_CMDS in legacy-fragment.config:
#   bash <workspace>/.github/actions/build-kernel/ikconfig-filter.sh <KERNEL_DIR> <OUT_DIR>/common
set -euo pipefail
KERNEL_DIR="${1:?usage: ikconfig-filter.sh <kernel dir> <out dir>}"
KERNEL_DIR="$(cd "$KERNEL_DIR" && pwd)"   # POST_DEFCONFIG_CMDS cwd is already $KERNEL_DIR
OUT="${2:?usage: ikconfig-filter.sh <kernel dir> <out dir>}"
VIEW="$KERNEL_DIR/arch/arm64/configs/ikconfig_view_defconfig"

cp "$OUT/.config" "$VIEW"
sed -i -E 's/^CONFIG_(KSU|SUSFS|SCHED_BORE|KPM)([A-Za-z0-9_]*)=.*$/# CONFIG_\1\2 is not set/' "$VIEW"

MK="$KERNEL_DIR/kernel/Makefile"
grep -qF '$(obj)/config_data: $(KCONFIG_CONFIG) FORCE' "$MK" \
  || { echo "ERROR: $(obj)/config_data rule not found in $MK" >&2; exit 1; }
sed -i 's|^$(obj)/config_data: $(KCONFIG_CONFIG) FORCE$|$(obj)/config_data: arch/arm64/configs/ikconfig_view_defconfig FORCE|' "$MK"
grep -qF 'config_data: arch/arm64/configs/ikconfig_view_defconfig FORCE' "$MK" \
  || { echo "ERROR: kernel/Makefile patch did not apply" >&2; exit 1; }

left="$(grep -cE '^CONFIG_(KSU|SUSFS|SCHED_BORE|KPM)' "$VIEW" || true)"
[ "${left:-0}" = "0" ] || { echo "ERROR: ${left} root markers still visible in view" >&2; exit 1; }

echo "[i] ikconfig view: $(wc -l < "$VIEW") lines, root markers hidden, header: $(sed -n '3p' "$VIEW")"
