#!/bin/bash
# Build-time /proc/config.gz "view" filter for TB320FC (final form).
# The IKCONFIG blob must look like the stock 5.10.233 config: no root markers,
# and none of the extra features this build adds may show up as enabled.
# Only the IKCONFIG blob is affected - the build keeps using .config untouched.
# Args: <kernel dir> <out dir> [wild_defconfig.fragment]
set -euo pipefail
KERNEL_DIR="${1:?usage: ikconfig-filter.sh <kernel dir> <out dir> [fragment]}"
KERNEL_DIR="$(cd "$KERNEL_DIR" && pwd)"
OUT="${2:?usage: ikconfig-filter.sh <kernel dir> <out dir> [fragment]}"
FRAG="${3:-}"
VIEW="$KERNEL_DIR/arch/arm64/configs/ikconfig_view_defconfig"

cp "$OUT/.config" "$VIEW"

# 1) Root / extra subsystems: stock never had these, so never show them.
sed -i -E 's/^CONFIG_(KSU|SUSFS|SCHED_BORE|KPM|NTSYNC)([A-Za-z0-9_]*)=.*$/# CONFIG_\1\2 is not set/' "$VIEW"

# 2) Every symbol our fragment enables, except the ones stock already enables.
if [ -n "$FRAG" ] && [ -f "$FRAG" ]; then
  grep -E '^CONFIG_[A-Za-z0-9_]+=(y|m)$' "$FRAG" | sed -E 's/=(y|m)$//' | while read -r sym; do
    case "$sym" in
      CONFIG_OVERLAY_FS|CONFIG_TMPFS_XATTR|CONFIG_TMPFS_POSIX_ACL|CONFIG_KALLSYMS|CONFIG_KALLSYMS_ALL) continue ;;
    esac
    sed -i -E "s|^${sym}=[ym]\$|# ${sym} is not set|" "$VIEW"
  done
fi

MK="$KERNEL_DIR/kernel/Makefile"
grep -qF '$(obj)/config_data: $(KCONFIG_CONFIG) FORCE' "$MK" \
  || { echo "ERROR: $(obj)/config_data rule not found in $MK" >&2; exit 1; }
sed -i 's|^$(obj)/config_data: $(KCONFIG_CONFIG) FORCE$|$(obj)/config_data: arch/arm64/configs/ikconfig_view_defconfig FORCE|' "$MK"
grep -qF 'config_data: arch/arm64/configs/ikconfig_view_defconfig FORCE' "$MK" \
  || { echo "ERROR: kernel/Makefile patch did not apply" >&2; exit 1; }

root_left="$(grep -cE '^CONFIG_(KSU|SUSFS|SCHED_BORE|KPM|NTSYNC)' "$VIEW" || true)"
[ "${root_left:-0}" = "0" ] || { echo "ERROR: ${root_left} root markers still enabled" >&2; exit 1; }

echo "[i] ikconfig view: $(wc -l < "$VIEW") lines, root markers hidden, header: $(sed -n '3p' "$VIEW")"
