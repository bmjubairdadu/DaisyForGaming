# DaisyForGaming v1.7 Release Notes

## Overview
**DaisyForGaming v1.7** is a thermal, boost-correctness and build-integrity release for the **Xiaomi Mi A2 Lite (daisy / daisy_sprout)** on Qualcomm Snapdragon 625 (MSM8953).

---

## Changes

### 1. Gradual thermal throttling
- CPU (`deca-cpu-max-step`) and GPU (`gpu1-step`) passive trips lowered from 95 deg C to 85 deg C, with 5 deg C hysteresis. They step down one frequency level at a time.
- Before, nothing throttled until 95 deg C. Cores could then reach the 105 deg C per-core trip, which clamps a core to minimum frequency until it cools to 90 deg C. That clamp caused the sudden FPS drops after long gaming sessions.
- The cooling state clamp in `cpu_cooling.c` is now applied before the state comparison.

### 2. Boost fixes
- `kernel/cgroup.c`: the DDR bus boost ran on every cgroup move because of a missing brace. It now runs only on app launch (a zygote child moving to `top-app`). The CPU part now uses `cpu_boost_kick_max()`; the old call was a no-op.
- kprofiles: fixed lock leaks on invalid input (a spinlock in `kp_set_mode()`, a mutex in `kp_set_mode_rollback()`). The blocking notifier is no longer called under a spinlock.
- cpu-boost: fixed a NULL dereference in `input_boost_freq` parsing. `boost_mode 0` no longer turns off input boost permanently. A touch now updates each cpufreq policy once (2 updates instead of 8). An already-active boost is only extended.
- schedutil ignores stale utilization from CPUs that have not reported within one WALT window.

### 3. Build and repository
- Seven headers and sources the build needs were never committed (`cpu_boost.h`, `xarray.h`, `asm-generic/kprobes.h`, the crypto acomp/scomp files, `lz4armv8`). Without them, a fresh clone failed to compile. They are now in the tree, and `dfg_build.sh` checks for them.
- `CONFIG_BUG` is enabled. `CONFIG_DYNAMIC_DEBUG` is disabled, which makes the uncompressed `Image` 3.4 MB smaller.
- The compile banner no longer includes git error text.
- AnyKernel3 device check is on.

### 4. Boot tuning
- Swappiness is 100, matching the kernel default. The old script set it back to 60.
- GPU: 216 MHz floor, with `force_bus_on` off.
- `top-app` schedtune boost lowered from 20 to 10. `system-background` limited to CPUs 0-3.

---

## Release Asset Verification
- **File Name:** `DaisyForGaming-v1.7-Gaming-12-10-2026.zip`
- **File Size:** 16,039,831 bytes (~15.3 MB)
- **SHA-256:** `ec4fd325cc3d29a3e1783e90aaadcf9300885cbf812692596d4f821d6e7a9e95`
- **Kernel Image:** `Image.gz-dtb`, 13,471,922 bytes
- **Build Banner:** `Linux version 4.9.337-DaisyForGaming (JUBAIR_HOSEN@DaisyForGaming) #19 SMP PREEMPT Thu Dec 10 18:20:16 +0600 2026`
- **Compiler:** Ubuntu Clang 21.1.8 + LLD 21.1.8, 0 warnings, 0 errors
- **Device Testing:** not yet flashed on a device
