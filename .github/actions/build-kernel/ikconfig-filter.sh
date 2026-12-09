#!/bin/bash
# Build-time /proc/config.gz view for TB320FC (factory-clone form).
# The IKCONFIG blob must be indistinguishable from the stock 1.1.478 kernel's
# /proc/config.gz, so we embed the config extracted from the factory boot image
# verbatim. The real .config is untouched - the build still uses it.
# Args: <kernel dir> <out dir> [wild_defconfig.fragment]  (3rd arg kept for compat)
set -euo pipefail
KERNEL_DIR="${1:?usage: ikconfig-filter.sh <kernel dir> <out dir> [fragment]}"
KERNEL_DIR="$(cd "$KERNEL_DIR" && pwd)"
OUT="${2:?usage: ikconfig-filter.sh <kernel dir> <out dir> [fragment]}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STOCK="$SCRIPT_DIR/ikconfig-factory.config"
VIEW="$KERNEL_DIR/arch/arm64/configs/ikconfig_view_defconfig"

[ -f "$STOCK" ] || { echo "ERROR: $STOCK missing" >&2; exit 1; }
cp "$STOCK" "$VIEW"

# Sanity: the clone must keep the factory values for load-bearing symbols.
grep -q '^CONFIG_BINFMT_ELF=y' "$VIEW" \
  || { echo "ERROR: factory config sanity failed (BINFMT_ELF)" >&2; exit 1; }
grep -q '^# CONFIG_USER_NS is not set' "$VIEW" \
  || { echo "ERROR: factory config sanity failed (USER_NS)" >&2; exit 1; }
if grep -q '^CONFIG_KSU=y' "$VIEW"; then
  echo "ERROR: root marker present in factory config" >&2; exit 1
fi

MK="$KERNEL_DIR/kernel/Makefile"
grep -qF '$(obj)/config_data: $(KCONFIG_CONFIG) FORCE' "$MK" \
  || { echo "ERROR: $(obj)/config_data rule not found in $MK" >&2; exit 1; }
sed -i 's|^$(obj)/config_data: $(KCONFIG_CONFIG) FORCE$|$(obj)/config_data: arch/arm64/configs/ikconfig_view_defconfig FORCE|' "$MK"
grep -qF 'config_data: arch/arm64/configs/ikconfig_view_defconfig FORCE' "$MK" \
  || { echo "ERROR: kernel/Makefile patch did not apply" >&2; exit 1; }

echo "[i] ikconfig view: factory clone, $(wc -l < "$VIEW") lines, header: $(sed -n '3p' "$VIEW")"
