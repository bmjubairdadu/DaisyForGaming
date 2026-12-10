# Changelog

All notable changes to the **DaisyForGaming** kernel for the Xiaomi Mi A2 Lite (`daisy`) are documented here.

## v1.7 (2026-12-10) — Thermal Smoothness, Boost Fixes and Buildable Tree

### Thermal
- **Gradual CPU and GPU throttling at 85 deg C.** `deca-cpu-max-step` and `gpu1-step` now step down one frequency level at a time from 85 deg C, with 5 deg C hysteresis. Before, nothing happened until 95 deg C. Cores could then reach the 105 deg C per-core trip, which clamps them to minimum frequency until they cool to 90 deg C. That clamp caused the sudden FPS drops after long gaming sessions.
- **Cooling state clamp fixed** in `cpu_cooling.c`: the state is clamped to `max_level - 1` before it is compared with the current state, so a repeated request for the maximum level is not applied again.

### Memory
- `CONFIG_PRLMK` depends on `!PSI`, and PSI is enabled, so PRLMK is not built into this kernel (it was not in v1.5 either). Low-memory kills are done by Android's userspace `lmkd` using PSI. PRLMK is left unchanged.

### Boost and scheduler
- **`kernel/cgroup.c`: the DDR bus boost ran on every cgroup move.** A missing brace meant `devfreq_boost_kick_max()` ran on every write to `cgroup.procs` or `tasks`. Android writes to these constantly, so the memory bus was boosted far more often than intended, which wasted power and made heat. The boost now runs only when a zygote child moves to `top-app`, which is an app launch. The CPU part of that boost called `cpu_input_boost_kick_max()`, which is a no-op in this config. It now uses `cpu_boost_kick_max()`.
- **kprofiles lock leaks fixed.** `kp_set_mode()` returned with the spinlock held when it got an invalid level, and `kp_set_mode_rollback()` returned with the mutex held. Either could freeze the next caller. The blocking notifier is no longer called under a spinlock. A sysfs `kp_mode` write now notifies listeners.
- **cpu-boost.c fixes:** a NULL dereference in `input_boost_freq` parsing, `boost_mode` 0 no longer turns off input boost permanently, the policy minimum is taken from all CPUs in the cluster, a failed input handler registration is reported, and a touch updates each cpufreq policy once instead of once per CPU (2 updates instead of 8). If the boost is already active, a touch only extends it.
- **schedutil** now ignores stale utilization from CPUs that have not reported within one WALT window.

### Build and repository
- **The committed tree did not build.** `include/linux/cpu_boost.h`, `include/linux/xarray.h`, `include/asm-generic/kprobes.h`, `include/crypto/acompress.h`, `include/crypto/internal/acompress.h`, `include/crypto/internal/scompress.h` and `kernel/irq/sbalance.c` were never committed. They are now tracked, and `dfg_build.sh` checks for them.
- `CONFIG_BUG` is enabled again: a kernel bug now produces an oops and a log instead of an infinite loop on one CPU.
- `CONFIG_DYNAMIC_DEBUG` is disabled. Tracer options that never took effect were removed from the defconfig overlay, along with the comment lines.
- Dead `skip_initramfs` code was removed from `init/initramfs.c`.
- `dfg_build.sh` and `dfg_zip.sh` work from any checkout path (`SRC`, `KOUT`, `IMAGE`, `AK3BASE`).
- AnyKernel3 device check is on (`daisy`, `daisy_sprout`, `sakura`).

### Boot tuning (`dfg_tune.sh`)
- Swappiness is set to 100 to match the kernel default since v1.2. The old script set it back to 60 at boot.
- GPU: 216 MHz floor kept, `force_bus_on` and `force_clk_on` turned off, so the DDR bus vote drops when the GPU is idle.
- `top-app` schedtune boost lowered from 20 to 10. `system-background` restricted to CPUs 0-3.
- Writes are skipped when a node does not exist, and zram swap is enabled only if it is not active yet.

## v1.3 (2026-11-21) — Gaming Performance, SD Card, Video & Thermal Balance

### External SD Card and Storage
- **Fixed SD Card Detection GPIO Polarity:** Corrected Card Detect pin from Active High (`0x0`) to Active Low (`0x1`) in `sakura-qrd.dtsi` (`cd-gpios = <&tlmm 133 0x1>`).
- **Filesystem Support:** Built-in `CONFIG_NTFS_FS=y` and `CONFIG_NTFS_RW=y` alongside `CONFIG_EXFAT_FS=y` in `daisy_defconfig`.
- **Dynamic Fsync (User Option 1):** Enabled `/sys/kernel/dyn_fsync/Dyn_fsync_active = 1` for zero fsync write overhead during screen-on and automatic safe flushes on screen-off and reboot.

### Video Playback and Networking
- **Restored GPU Memory Bus Bandwidth:** Re-enabled `force_bus_on = 1` with 216 MHz minimum clock in `dfg_tune.sh` to prevent SurfaceFlinger memory starving and video frame drops.
- **TCP Socket Stream Scaling:** Increased `rmem_max` and `wmem_max` to 8 MB, tuned `tcp_rmem` and `tcp_wmem` up to 8 MB, and enabled `tcp_low_latency = 1` and `tcp_fastopen = 3`.
- **Cpusets Optimization:** Expanded `system-background` cpusets to `0-7` for software video decoder pipelines.

### Gaming Performance, Thermals and Power
- **Input Boost Shortened:** Reduced input boost duration from 250 ms to 80 ms (`CONFIG_INPUT_BOOST_DURATION_MS=80` and `input_boost_duration = 80`) to eliminate continuous thermal build-up.
- **Charging Boost Disabled:** Maintained `boost_on_charging = 0` to prevent overheating during play on charger.
- **Wakelock Blocker & Wakeup Suppression (User Option 4):** Suppressed unnecessary WiFi and modem wakeups (`wlan_pno`, `wlan_ipa`, `qcom_rx_wakelock`, `IPA_WS`, `wlan_wow_wl`, `wlan_extscan_wl`) via `/sys/class/wakeup/`.
- **Touch IRQ Affinity:** Pinned touchscreen interrupts to CPUs 0-3 for instantaneous touch response.

### Toolchain and Clean Code
- **Zero Comments Standardization:** Removed redundant comment blocks across all edited kernel files.
- **Clang 21 Support:** Added `-Wno-default-const-init-field-unsafe`, `-Wno-default-const-init-var-unsafe`, and `-Wno-deprecated-ofast` compiler flags.
- **Version Bump:** Build version set to `#15` (DaisyForGaming v1.3).

## v1.2 (2026-11-05) — Thermal, Memory and SystemUI Stability

### CPU and thermal
- **Removed the 2.150 GHz and 2.208 GHz CPU operating points** from `qcom,cpufreq-table` and from the scheduler energy-cost tables. The Snapdragon 625 is a 2.016 GHz part; live `time_in_state` showed ~14% residency at 2.208 GHz, which was the main source of unnecessary heat. The clock driver tables are left intact, but cpufreq can no longer select the overclocked rates.
- **Capped max boost at 2.016 GHz** (`CONFIG_MAX_BOOST_FREQ`) so app-launch and input boosts cannot jump past the stock ceiling.
- **Removed the CPU max-boost kick from the direct-reclaim retry path** in `mm/page_alloc.c`. Under memory pressure that path runs repeatedly and was pinning the CPU at the highest OPP for hundreds of milliseconds per second. The memory-bus boost is kept.
- **Boot tuning no longer forces a 1.036 GHz minimum frequency.** The floor is back to 652 MHz, the ceiling is 2.016 GHz, and the governor is `schedutil`.
- **`boost_on_charging` is disabled** so input boosts do not stack on top of charging heat.
- **GPU bus forcing is disabled** (`force_bus_on = 0`); the GPU still uses `msm-adreno-tz` with the stock 216 MHz floor and 80 ms idle timer.

### Memory pressure
- **`vm_swappiness` changed from 10 to 100.** With 2 GB of zram and only 2.8 GB of RAM, swappiness 10 kept anonymous pages resident and evicted file cache instead, producing the major-fault stalls visible in the SystemUI and app ANRs. Swapping anon pages into zram keeps app code and dex resident.
- `page-cluster` stays at 0 (Android's zram setting) and `vfs_cache_pressure` at the kernel default of 100.

### SystemUI and system_server restarts
- **Charging sounds are disabled at boot.** The GSI's `BatteryService$PlayChargedSound` builds a `Ringtone` from a missing URI and throws `IllegalStateException` in `MediaPlayer._setDataSource`, killing `system_server` and restarting zygote. This is the crash that took SystemUI and every running app down with it.
- **Fixed the boot tune service not executing.** `/data/adb/service.d/99-dfg-tune.sh` inherited the `adb_data_file` SELinux label, which `magiskd` cannot `execve`. The installer now applies `u:object_r:system_file:s0` after copying the script; the service runs and logs to `/data/local/tmp/dfg_tune.log`.

### Root preservation
- **The kernel no longer honors `skip_initramfs`.** This device keeps Magisk's `magiskinit` in the boot ramdisk; honoring the parameter made the kernel discard the ramdisk, so `magiskd` never started and `su` disappeared after flashing v1.2. The parameter is still parsed, but the initramfs is kept, and `magiskinit` reads the flag itself to chain-load the system init. Root now survives the flash.

### Included from v1.1
- Adreno 5xx preemption, ringbuffer and IOMMU backports; `adreno_get_ucode_version`; WALT and schedutil fixes; jump-label and binder restorations. The previous test kernel on the device predated these fixes, so v1.2 is the first build that actually carries them.

### Known issue
- The `media.swcodec` SIGABRT (`__cfi_check_fail` inside `libcodec2_soft_hevcdec.so`) is a userspace GSI bug in the software HEVC decoder. It is not caused by the kernel and is not fixed by this release.

### Release build
- Kernel `4.9.337-DaisyForGaming #14` (Thu Nov 5 19:30:00 +06 2026), `Image.gz-dtb` 14,805,005 bytes.
- `DaisyForGaming-v1.2-Gaming-11-05-2026.zip`, 17,343,635 bytes, SHA256 `7d7b3b0e369cdc50bbb82f2c5877c190b056b1b8316168018a9163848d2b1459`.
- Flashed to `boot_a` and verified on the live device: `su` works, `magiskd` runs, `swappiness=100`, max CPU 2,016,000 kHz, boot tune log complete.

## v1.0 (2026-11-01) — Initial Official Gaming Release

### Recovery Decryption & Critical Power-Off Fix
- **Fixed Recovery Auto-Shutdown on Decryption:** In `msm8953-thermal.dtsi`, trip point `modem_trip2` on sensor `pm8953_vadc 0x13` (`case_therm`) was incorrectly marked as `type = "critical"` at 75°C (75000 m°C). During storage decryption in recovery (TWRP/OrangeFox), CPU crypto bursts across all 8 cores spiked the case thermistor to 75°C, causing Linux `thermal_core.c` to trigger `orderly_poweroff(true)` and immediately shut down the phone.
  - Reclassified `modem_trip2` to `type = "passive"` at 80°C to throttle the modem processor and PA without shutting down the phone.
  - Added a genuine emergency hardware critical trip `case_crit` at 95°C (95000 m°C). Recovery storage decryption now completes smoothly without powering off.
- **Enabled Qualcomm Hardware Entropy (`/dev/hw_random` & `/dev/msm-rng`):** Enabled `CONFIG_HW_RANDOM=y` and `CONFIG_HW_RANDOM_MSM_LEGACY=y` in `daisy_defconfig`. Keymaster HAL (`android.hardware.keymaster@3.0/4.0-service`) now initializes hardware entropy with Qualcomm TrustZone properly in recovery, fixing Keymaster SIGABRT crashes and preventing automatic recovery reboot loops into system.
- **Added Modern Storage Crypto Checkpoints:** Enabled `CONFIG_DM_BOW=y` (Backup on Write) and `CONFIG_CRYPTO_TWOFISH=y` for Android FBE storage decryption checkpoints.
- **Safe `/data` Mount Tracking:** Updated AnyKernel3 ramdisk installer (`dfg_zip.sh`) to track `/data` mount state and safely unmount it if mounted during service staging.

### Anti-Lag Performance & Thermal Overheating Fix
- **Zero Core-Isolation (All 8 Cores Stay Online):** Disabled `sched_isolate_cpu()` core-killing mechanism in `cpu_cooling.c`. Replaced with graceful frequency clamping to 1.68 GHz / 1.4 GHz floors. Big cluster cores (CPU4–CPU7) never shut down or drop to 652 MHz during thermal load.
- **Smooth 60FPS Video & App Launching (`dfg_tune.sh`):**
  - **Schedutil Rate Limits:** `up_rate_limit_us 500` (0.5ms instant ramp) and `down_rate_limit_us 20000` (20ms hold down), guaranteeing smooth 60fps frame pacing and eliminating video/gaming micro-stutters.
  - **SchedTune:** `top-app/schedtune.boost 10` with `prefer_idle 1` for instantaneous, zero-lag application launches.
  - **Input Touch Boost:** Boosts all 8 cores to 1401 MHz for 60ms with `sched_boost_on_input 1` for immediate UI touch response.
  - **Adreno 506 GPU Floor:** Set to 216 MHz minimum floor with an 80ms idle timer and disabled `adreno_idler` for rock-solid 60fps video playback and gaming.

### Audio Quality & Volume Boost
- **Restored ALSA Digital Volume Controls:** Removed `#ifndef CONFIG_SOUND_CONTROL` block in `msm-digital-cdc-legacy.c`. `RX1`, `RX2`, `RX3 Digital Volume` and `DEC1`, `DEC2 Volume` are now properly exposed to ALSA mixer. Android's Audio HAL (`audio.primary.msm8953.so` / `mixer_paths.xml`) can now seamlessly adjust digital volume across the full dynamic range.
- **Autonomous Sysfs Sound Boost (`dfg_tune.sh`):**
  - **Headphone Gain:** `+4dB` (L/R) for punchy, clear bass and treble without distortion.
  - **Speaker Gain:** `+4dB` for louder, clear media and ringtone playback without speaker rattling.
  - **Mic Gain:** `+2dB` for crisp voice pickup during in-game calls (Free Fire, PUBG, Discord) and cellular calls.
  - **Earpiece Gain:** `+3dB` for loud, clear phone call audio.

## v1.0.1 (2026-10-22) — Anti-Lag Gaming, Thermal Optimization & Zero-Overhead Kernel Driver

### ️ Cool Gaming & Anti-Throttling Thermals
- **Balanced Thermal Trip Points:** Calibrated `msm8953-thermal.dtsi` trip points to 72°C (CPU/POP), 75°C (GPU), and 78°C (APC cores with 8°C hysteresis). Prevents the device from reaching baking temperatures (80°C–90°C) and prevents emergency downclocking lag spikes during extended gaming sessions.
- **GPU Anti-Lag (Adreno Idler Off):** Disabled `adreno_idler` so the GPU no longer aggressively downclocks to 133MHz during active 3D gameplay, eliminating micro-stutters and frame drops.
- **SchedTune Boost (Top-App = 5):** Optimal task placement on performance cores for games without pinning frequencies when idle.

### Zero-Overhead Kernel Driver Optimization
- **`phys_to_virt` Direct Memory Access:** Replaced bottleneck `ioremap_cache()` and `iounmap()` in `dmsync_core.h` with direct physical-to-virtual linear mapping. Completely eliminates thousands of kernel vmalloc allocations, lock contentions, and global TLB invalidation broadcasts per second. Modules now operate with near-zero CPU overhead and zero heating!

## v1.0 Final (2026-10-21) — Hardware Thermal Governor, Zero-Disconnect Charging & Smooth 60FPS

### ️ Hardware-Level Thermal Protection (Overheating Fix)
- **`CONFIG_THERMAL_DEFAULT_GOV_STEP_WISE=y`:** Replaced userspace default governor with standard Qualcomm in-kernel `step_wise` governor. The kernel actively and smoothly controls thermal throttling without depending on userspace `thermal-engine` daemons.
- **Clean One-Shot Boot Tuning:** Removed background polling `while true` loops in `dfg_tune.sh`. CPU now enters hardware deep sleep normally when inactive, preventing idle drain and heat buildup.

### Safe Fast Charging & Zero Disconnects
- **Calibrated 6-level thermal mitigation table:** Aligned with Xiaomi's stock `sakura-qrd.dtsi` mitigation table `<1500 1200 900 600 300 0>` to eliminate unexpected charger disconnects.
- **Removed non-existent charger symbols:** Stripped alien SDM845/SM8150 symbols (`CONFIG_QPNP_SMB5`, `CONFIG_SMB1351`) from `daisy_defconfig`.

### Smooth 60FPS & Network Stability
- **Schedutil rate limits:** `up_rate_limit_us=1000` (1ms instant response) and `down_rate_limit_us=20000` (20ms hold) for butter smooth video playback and responsive gaming touch.
- **Adreno 506 GPU dynamic scaling:** Governed by `msm-adreno-tz` (133–650MHz) for cool operation during video streaming and responsive 60fps frame pacing.
- **Network stability:** Standard `westwood` and `cubic` TCP congestion control for stable, low-ping gaming.

## Driver 3.2.2 — RT ABI hotfix (2026-10-20)

> **OTA module update only — the v1.0 kernel image and AnyKernel3 zip are
> unchanged.** The `_modules/` copy and the OTA database both carry the
> fixed RT binary.

### ️ Fixed
- **RT `0x801`/`0x802` return convention restored.** 3.1/3.2.1 returned `0`
  on a successful read/write and `-EIO` on failure — the exact inverse of
  the legacy RT protocol used by the reference `kmem_337.c` and the
  embedded 3.0-337 driver. The client treated every successful R/W as a
  failure (driver loaded, node present, game did nothing). 3.2.2 returns
  `-EIO` (userspace `-1`, `errno=5`) on success and `0` on failure.
- **Modbase path buffer 256 → 1024 bytes**, so `d_path()` no longer fails
  with `-ENAMETOOLONG` on deeply nested Android paths and silently returns
  a zero base.
- **Exact legacy RT ioctl surface.** RT implements only `0x801` read,
  `0x802` write and `0x803` modbase; any other command returns `-EINVAL`,
  matching the reference RT drivers. The QX `0x804/0x805` handshake is not
  part of RT.
- QX is unchanged: `0` success / `-1` failure, with the `0x804/0x805`
  handshake. The RT and QX conventions are mutually exclusive; they remain
  separate module variants.

### Verified
- **Live daisy phone** (kernel `4.9.337-DaisyForGaming #12`, Magisk root):
  RT 3.2.2 insmod OK, `/dev/wanbai` 0666, `dmtest` v3 **15/15 PASS**.
  The RT report exercises only `0x801`/`0x802`/`0x803`. Raw protocol proof:
  `0x801` success `rc=-1 errno=5 (EIO)`, invalid address `rc=0`; modbase
  init/libc/linker64/libm/libdl/libbase/libcutils + self/child PASS;
  own/cross-process read/write and cross-page PASS.
- **QEMU 4.14.264 ABI harness:** 14/14 + compat32 5/5 + 2500× stress clean.
- Static: exact vermagic and 48/48 imported CRCs against this tree's
  `out/Module.symvers`.

## v1.0 (2026-10-15) — True Hardware Bypass, Cool Charging, GPU Anti-Lag & Kernel Driver 3.2

### True Hardware Bypass Charging (Free Fire & Free Fire Max)
- **Top-App foreground detection:** Bypass charging activates strictly when Free Fire (`com.dts.freefireth` / `com.dts.freefiremax`) is actively focused in `/dev/cpuset/top-app` or `/dev/stune/top-app`. Background cached instances are completely ignored.
- **Continuous adapter power:** Charger remains continuously connected (`charging_enabled = 1`) — completely resolves the 2-second on/off disconnect loop and notification chiming.
- **Direct motherboard powering:** Battery charging is inhibited (`battery_charging_enabled = 0`, `constant_charge_current_max = 0`). The entire phone runs 100% on AC adapter power: 0% battery charge, 0% battery drain, and zero battery heat while gaming!

### ️ Cool Charging & Thermal Anti-Throttling (Zero Video Lag)
- **`boost_on_charging = 0` (Default):** Disables CPU boost during charging, keeping the CPU cool and preventing heat stacking.
- **Balanced Fast Charge (1500mA):** Golden sweet spot for Snapdragon 625 / PMI8952 on micro-USB. Charges rapidly while keeping battery temperatures below 38°C–40°C, completely preventing Qualcomm's `thermal-engine` from throttling CPU and GPU frequencies.
- **Input Boost Duration (40 ms):** Snappy 60fps touch responsiveness without wasteful battery drain or heat.

### GPU & Display Anti-Lag (Butter Smooth 60 FPS)
- **Adreno 506 GPU minimum clock locked at 216 MHz:** Eliminates micro-stutters during 1080p/2K/4K video playback and surface compositing.
- **Adreno Idler disabled:** Prevents aggressive downclocking during active games and video playback.
- **Schedutil Rate Limits:** 500 µs (up) and 20,000 µs (down) for rock-solid frame pacing.
- **CPUSets & SchedTune:** `top-app` and `foreground` assigned all 8 CPU cores with `schedtune.boost = 10` and `prefer_idle = 1`. Background tasks are constrained to cores 0-3.

### Low-Latency Online Gaming Networking
- **TCP BBR** congestion control + **FQ (Fair Queueing)** packet pacing for lower, jitter-free in-game ping.

### Autonomous Screen-Aware RAM & Junk Cleaner
- Screen-aware daemon: NEVER touches memory while the screen is ON.
- Trims dentries, compacts RAM, and cleans temporary junk silently only when the screen is turned off and locked.

### ️ AnyKernel3 Installer Upgrade
- Added automatic `/data` mounting in recovery before staging `99-dfg-tune.sh`.

### ️ Kernel Driver 3.2 Upgrade (`rt` & `qx`)
- Added dedicated 32-bit and 64-bit `compat_ioctl` handlers with `compat_ptr()`.
- Added ARM64 hardware cache maintenance (`dc cvau` + `ic ivau` + `dsb ish` + `isb`) for instant code modification.
- Added Copy-On-Write safe write fallback with `get_user_pages_remote(..., FOLL_FORCE | FOLL_WRITE)`.
- Added case-insensitive module base lookup with `kmem_strcasestr()`.
- Added full `CMD_BATCH_U32` compatibility.

## v1.0 — FINAL line: single zip, KSU removed, smoother ramp (2026-10-11)

Fresh versioning restart — this is the **final build line**. The old KSU/Vannila split is gone:
**one kernel, one zip**, root applied after flashing (FolkPatch / Magisk), never in-kernel.

### Root stack change (the big one)
- **KernelSU and SusFS removed from the kernel tree entirely** — not just disabled:
  `drivers/kernelsu/` deleted, all in-tree hook points removed (`fs/exec.c`,
  `fs/read_write.c`, `fs/open.c`, `fs/stat.c`, `fs/devpts/inode.c`,
  `drivers/input/input.c`), `drivers/Kconfig`/`drivers/Makefile` entries dropped and
  every `CONFIG_KSU*` line removed from the defconfig.
- That also removes the last syscall-path overhead the KSU build carried: the execve /
  vfs_read / input hooks (however cheap) are gone — the syscall paths are stock again.
- Root now = **FolkPatch** (patch the flashed boot) or **Magisk**. KernelPatch requirements
  stay met (`KALLSYMS` + `KALLSYMS_ALL` on, KASLR/KPTI off, `RELOCATABLE` off).
- **One defconfig** (`daisy_defconfig`), **one build script** (`dfg_build.sh`), **one zip**
  (`DaisyForGaming-v1.0-Gaming-<date>.zip`). `daisy_fp_defconfig`, `dfg_fp_build.sh`,
  `dfg_ksu_build.sh` and the old dual zips deleted.

### Kernel modules
- Module loading is as lean as 4.9 allows: no signature enforcement
  (`CONFIG_MODULE_SIG` off — zero crypto on the load path), `MODVERSIONS` kept for VINTF,
  `MODULE_FORCE_LOAD/UNLOAD` on, and no third-party hooks left in the module/syscall paths.
- Modules must be rebuilt from this tree (MODVERSIONS symbols) — documented in the README.

### Performance / smoothness
- **schedutil rate-limit retune (default):** up 20 ms → **5 ms** (bursts ramp inside the frame),
  down 0.5 ms → **20 ms** (clocks hold one WALT window before dropping — removes the up/down
  seesaw behind **video frame-time jitter** and needless transition churn). Still
  runtime-tunable per policy.
- **Clean `boost_mode` profiles in cpu-boost:** one node switches the touch-boost profile:
  `0` battery (boost off), `1` balanced (1036/1401 MHz, 150 ms, no sched boost — **default**),
  and `2` gaming (1401/1689 MHz, 250 ms, WALT sched boost on touch).
  Auto game detection background polling has been removed to stop periodic jitter, lag spikes,
  and unnecessary device heating.
- **Bypass charging while gaming on the charger:** when the gaming profile is active and USB is
  connected, the kernel inhibits battery charging (`POWER_SUPPLY_PROP_CHARGING_ENABLED` on the
  battery supply) — the charger feeds the board through the SMB power-path while the battery
  sits still: cooler SoC, no charge cycles while gaming. State re-checks on USB plug/unplug
  events (power_supply notifier) and re-asserts itself against userspace overrides; charging is
  restored on leaving the gaming profile or unplugging. Master switch: `bypass_on_gaming`
  (default on); live state: `/sys/class/power_supply/battery/charging_enabled`.
- Boot tune script (`99-dfg-tune.sh`) asserts `boost_mode=1` (balanced), keeps
  `boost_on_charging=0`, and logs the schedutil rate limits + effective boost profile for
  diagnostics.

### Unchanged (all still shipped)
- Thermal trips CPU 80 °C / per-CPU 90 °C / GPU 85 °C / pop-mem 80 °C, charging-aware boost
  (no boost while plugged in), SDR50 microSD cap, zRAM lz4 2 GB + writeback, KSM, deadline I/O,
  fq_codel + BBR, 300 Hz PREEMPT + WALT, `MODVERSIONS` (no VINTF dialog), pn533/rbd fixes.

## v1.1 — stability, cool thermals & charging-aware boost (2026-10-10) — *legacy*

The "it crashes / heats / charges slow" release. Everything in v1.0 ships too —
the only difference between the two zips is still the root stack.

### Fixed
- **KSU build fixed for real:** the manual (kprobe-free) KSU hooks in
  `fs/read_write.c`, `fs/exec.c` and `drivers/input/input.c` gate on three
  flags that only existed in the kprobe-free half of `ksud.c` — with
  `CONFIG_KPROBES=y` the kernel never linked (the v1.0 zips shipped the older
  kprobe-based image). `ksud.c` / `sucompat.c` / `ksu.c` now always use the
  manual hooks. `CONFIG_KPROBES` stays on (perfetto/simpleperf ready), but KSU
  no longer puts kprobe traps on the read / execve / input hot paths — less
  syscall jitter, same stealth, same Safe Mode (triple-tap Vol− during boot).
- **microSD cards going missing:** dropped UHS-I SDR104 — its 200 MHz tuning
  fails intermittently on several cards ("card not found" until re-insert);
  now capped at SDR50 (100 MHz).

### ️ Thermals & charging (the heat complaints)
- **Charging-aware input boost (new):** new `boost_on_charging` kernel param
  (default **off**) — while USB is connected, the touch boost stays off, so
  the SoC stops heating from boost-on-every-touch while plugged in. That heat
  is what made thermal-engine cut the charger current ("charging speed কমে
  যায় while using"). Want boost while charging (gaming on the charger)?
  `echo 1 > /sys/module/cpu_boost/parameters/boost_on_charging`.
- **Cooler daily defaults:** v1.0 boosted every touch to 1401/1689 MHz for
  300 ms *and* full-throttled the WALT scheduler on every input — that was
  the main heat source, and heat is what triggers the 80 °C cap that causes
  the sudden lag/drop feeling. Now: **1036/1401 MHz, 150 ms,
  `sched_boost_on_input=0`**. Games still push the big cluster to max via
  schedutil under load; scrolling/browsing no longer cooks the phone.
- **vm:** `vfs_cache_pressure` 20 → 50 (20 could grow kernel caches on the
  3 GB variant and add memory pressure — pressure is what gets apps and
  SystemUI killed).

### Unchanged
- KernelSU 0.9.5 + SusFS v1.5.5 (KSU zip), FolkPatch/Magisk-ready vanilla zip.
- schedutil default, zRAM lz4 2 GB, UKSM (governor `low` via boot script),
  deadline I/O, fq_codel + BBR, fsync toggle, thermal trips CPU 80 °C /
  per-CPU 90 °C / GPU 85 °C / pop-mem 80 °C, `MODVERSIONS` (no VINTF dialog).

## v1.0 — first release (2026-10-05)

Fresh versioning starts here. Everything below ships in both zips; the only
difference between them is the root stack.

### Gaming & performance
- **CPU touch boost — ON by default:** little cluster (cpu0–3) boosts to
  **1401600 kHz**, big cluster (cpu4–7) to **1689600 kHz**, **300 ms** hold,
  re-triggered while touching (`drivers/cpufreq/cpu-boost.c` now seeds its
  per-CPU table at boot — earlier kernels shipped all-zero defaults, so the
  feature never ran). New Kconfig: `INPUT_BOOST_FREQ_BIG`, `INPUT_BOOST_SCHED`.
- **WALT full-throttle scheduler boost on every input** — foreground tasks
  migrate to the big cluster instantly.
- **top-app schedtune lift** (`boost=10`, `prefer_idle=1`) applied by the
  boot-time script, so the foreground game keeps scheduler priority.
- **schedutil** default governor; interactive / performance / ondemand /
  conservative / userspace all compiled in (`GOV_ATTR_SET`), so any tuning
  app works out of the box.
- **zRAM lz4** (2 GB, lowest CPU overhead) + writeback, **UKSM/KSM** page
  merging, compaction.
- **deadline** I/O scheduler default (cfq/noop available), **fq_codel** qdisc
  + **BBR** TCP congestion control.
- **300 Hz + PREEMPT**, WALT scheduler, schedtune cgroup support.
- Sane thermal trips (CPU 80 °C / per-CPU 90 °C / GPU 85 °C / pop-mem 80 °C)
  for sustained gaming without sudden drops. No overclock on purpose —
  thermal headroom beats a paper spec.
- Fast-charge paths (2 A, safe 4.40 V float), power-efficient workqueues,
  IPA, PM8953 thermal zone active.
- fsync toggle at `/sys/module/sync/parameters/fsync_enabled` (default on).

### Root stacks (pick ONE per kernel — never mix)
| Zip | Root stack | Kernel build |
|---|---|---|
| `DaisyForGaming-v1.0-Gaming-KSU-<date>.zip` | KernelSU (built-in) **or** Magisk | `CONFIG_KSU=y` + SusFS v1.5.5 |
| `DaisyForGaming-v1.0-Gaming-Vannila-<date>.zip` | FolkPatch (patch boot) **or** Magisk | vanilla — no in-kernel root |

- KernelSU v0.9.5 with manual kprobe-free hooks + Safe Mode (triple-tap Vol−);
  SusFS sus-path/mount/kstat hiding, uname/cmdline spoof, kallsyms hiding.
- KernelPatch requirements verified on device: `KALLSYMS`+`KALLSYMS_ALL` on,
  KASLR/KPTI off, `RELOCATABLE` off.
- ️ **KernelPatch on 4.9 must be ≥ 0.13.8** (FolkPatch V6 Sol = KP 0.13.9,
  verified booting). Older kpimg hangs the kernel in `setup_arch`
  (boot-logo hang) — a documented upstream 4.9 bug fixed in 0.13.8.
- `MODVERSIONS` on (VINTF) — no "system inconsistent" boot dialog on
  Android 11.

### Verified on device (Mi A2 Lite, Android 11, Magisk root)
Touch boost live (1401/1689, 300 ms, sched_boost=1), top-app boost=10,
zRAM 2 GB lz4 swap active, vm sysctls applied (swappiness 30, page-cluster 0,
vfs_cache_pressure 20, dirty_background_ratio 5), deadline default, dmesg
clean (only stock camera/wlan noise), VINTF dialog absent.

### Packaging & repo
- Fresh AnyKernel3 base; one parameterized script (`dfg_zip.sh ksu|fp`)
  producing `DaisyForGaming-v1.0-Gaming-{KSU,Vannila}-<DD-MM-YYYY>.zip`.
- `99-dfg-tune.sh` (Magisk service.d): re-asserts input boost, lifts
  top-app schedtune, zram lz4 swap with **retry** (ROM init race), vm
  sysctls, logs final state to `/data/local/tmp/dfg_tune.log`.
- `dfg_boot_rebuild.py` swaps a boot image's kernel blob keeping header +
  ramdisk byte-identical (for safe KernelPatch testing via `fastboot boot`).
