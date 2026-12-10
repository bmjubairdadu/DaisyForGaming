#!/usr/bin/env bash
SRC="${SRC:-$(cd "$(dirname "$0")" && pwd)}"
cd "$SRC" || exit 1
KOUT="${KOUT:-$SRC/out}"

export ARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export CROSS_COMPILE_ARM32=arm-linux-gnueabi-
export PATH=$PATH:/usr/lib/ccache
export LLVM=1 LLVM_IAS=1
export KBUILD_BUILD_USER=JUBAIR_HOSEN KBUILD_BUILD_HOST=DaisyForGaming
export KBUILD_BUILD_VERSION=19
export KBUILD_BUILD_TIMESTAMP="${KBUILD_BUILD_TIMESTAMP:-$(date "+%a %b %e %H:%M:%S %z %Y")}"

LOG=$SRC/.dfg_build.log
: > "$LOG"

echo "toolchain: $(clang --version | head -1)"

echo "=== pre-build source checks ==="
if grep -q '^CONFIG_KSU=' arch/arm64/configs/daisy_defconfig drivers/Makefile 2>/dev/null; then
  echo "FATAL: CONFIG_KSU reference still in tree"; exit 1
fi
if [ -d drivers/kernelsu ]; then
  echo "FATAL: drivers/kernelsu still present"; exit 1
fi
grep -q 'CONFIG_LOCALVERSION="-DaisyForGaming"' arch/arm64/configs/daisy_defconfig \
  && echo LOCALVERSION_OK || { echo "FATAL: LOCALVERSION wrong"; exit 1; }
grep -q '^CONFIG_KALLSYMS_ALL=y' arch/arm64/configs/daisy_defconfig \
  && echo KALLSYMS_OK || { echo "FATAL: KALLSYMS_ALL off (FolkPatch needs it)"; exit 1; }
grep -q '^CONFIG_KPROBES=y' arch/arm64/configs/daisy_defconfig \
  && echo KPROBES_OK || { echo "FATAL: KPROBES off"; exit 1; }
grep -q '^CONFIG_MODVERSIONS=y' arch/arm64/configs/daisy_defconfig \
  && echo MODVERSIONS_OK || { echo "FATAL: MODVERSIONS off (VINTF)"; exit 1; }
grep -q '^CONFIG_MAX_BOOST_FREQ=2016000' arch/arm64/configs/daisy_defconfig \
  && echo BOOST_CAP_OK || { echo "FATAL: MAX_BOOST_FREQ is not 2016000"; exit 1; }
grep -q '^CONFIG_NTFS_FS=y' arch/arm64/configs/daisy_defconfig \
  && echo NTFS_OK || { echo "FATAL: CONFIG_NTFS_FS not enabled"; exit 1; }
grep -q '^CONFIG_WLAN_FEATURE_RX_WAKELOCK=y' arch/arm64/configs/daisy_defconfig \
  && echo WLAN_WAKELOCK_OK || { echo "FATAL: CONFIG_WLAN_FEATURE_RX_WAKELOCK not enabled"; exit 1; }
grep -q 'cd-gpios = <&tlmm 133 0x0>;' arch/arm64/boot/dts/qcom/sakura/sakura-qrd.dtsi \
  && echo SDCARD_CD_POLARITY_OK || { echo "FATAL: SD Card CD GPIO polarity wrong"; exit 1; }
grep -q 'down_rate_limit_us = 20000;' kernel/sched/cpufreq_schedutil.c \
  && echo SCHEDUTIL_RATE_OK || { echo "FATAL: schedutil down_rate_limit_us wrong"; exit 1; }
if grep -q '^CONFIG_CPU_INPUT_BOOST=y' arch/arm64/configs/daisy_defconfig; then
  echo "FATAL: conflicting CONFIG_CPU_INPUT_BOOST enabled"; exit 1
fi
if grep -q '^CONFIG_DYNAMIC_FSYNC=y' arch/arm64/configs/daisy_defconfig; then
  echo "FATAL: unsafe CONFIG_DYNAMIC_FSYNC enabled"; exit 1
fi
if grep -A8 'qcom,cpufreq-table' arch/arm64/boot/dts/qcom/msm8953.dtsi \
    | grep -qE '2(150400|208000)'; then
  echo "FATAL: overclocked CPU OPP still in cpufreq-table"; exit 1
fi
grep -q 'int vm_swappiness = 100;' mm/vmscan.c \
  && echo SWAPPINESS_OK || { echo "FATAL: swappiness is not 100"; exit 1; }
for h in include/linux/cpu_boost.h include/linux/xarray.h include/asm-generic/kprobes.h include/crypto/acompress.h include/crypto/internal/acompress.h include/crypto/internal/scompress.h crypto/acompress.c crypto/scompress.c lib/lz4/lz4armv8/lz4accel.c lib/lz4/lz4armv8/lz4accel.h lib/lz4/lz4armv8/lz4armv8.S; do
  [ -f "$h" ] || { echo "FATAL: missing $h"; exit 1; }
done
echo DEFCONFIG_OK

make O="$KOUT" ARCH=arm64 daisy_defconfig
make O="$KOUT" ARCH=arm64 olddefconfig

echo "=== sanity (must be vanilla-shaped for FolkPatch/Magisk) ==="
grep -E '^CONFIG_LOCALVERSION=' "$KOUT"/.config
echo "KSU lines in config: $(grep -c '^CONFIG_KSU' "$KOUT"/.config)  (expect 0)"
echo "SusFS lines in config: $(grep -c 'SUSFS' "$KOUT"/.config)  (expect 0)"
grep -E '^CONFIG_KALLSYMS=|^CONFIG_KALLSYMS_ALL=|^CONFIG_KPROBES=|^CONFIG_MODVERSIONS=' "$KOUT"/.config
grep -E '^CONFIG_CPU_BOOST=|^CONFIG_INPUT_BOOST_FREQ=|^CONFIG_INPUT_BOOST_FREQ_BIG=|^CONFIG_INPUT_BOOST_DURATION_MS=|^CONFIG_INPUT_BOOST_SCHED=|^CONFIG_ZRAM_DEFAULT_COMP_ALGORITHM=' "$KOUT"/.config
grep -E '^CONFIG_NTFS_FS=|^CONFIG_EXFAT_FS=|^CONFIG_WLAN_FEATURE_RX_WAKELOCK=' "$KOUT"/.config

echo "=== build (this takes a while) ==="
rm -f "$KOUT"/arch/arm64/boot/Image* "$KOUT"/arch/arm64/boot/Image.gz-dtb
make O="$KOUT" ARCH=arm64 -j"$(nproc)" 2>&1 | tee "$LOG" | tail -25
if [ ! -f "$KOUT"/arch/arm64/boot/Image.gz-dtb ]; then
  echo "FATAL: Image.gz-dtb build failed!"
  grep -E 'error:|Error [0-9]|fatal error:' "$LOG" | head -20
  exit 1
fi
echo "--- warnings count: $(grep -c 'warning:' "$LOG" 2>/dev/null) ---"

ls -l "$KOUT"/arch/arm64/boot/Image.gz-dtb && echo IMAGE_OK

echo "=== banner + absence checks ==="
strings "$KOUT"/vmlinux 2>/dev/null | grep -m1 'Linux version 4\.9'
echo "KSU strings:   $(strings "$KOUT"/vmlinux 2>/dev/null | grep -c -i kernelsu)  (expect 0)"
echo "SusFS strings: $(strings "$KOUT"/vmlinux 2>/dev/null | grep -c -i susfs)  (expect 0)"
echo "input boost:   $(strings "$KOUT"/vmlinux 2>/dev/null | grep -c 'input boost on by default')"
echo "boost_mode:    $(strings "$KOUT"/vmlinux 2>/dev/null | grep -c 'boost_mode')  (expect >=1)"

echo BUILD_DONE
