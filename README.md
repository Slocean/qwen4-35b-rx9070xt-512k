# Qwen4-35B-A3B (512K / 256K / 128K) on AMD RX 9070 XT 16GB + 32GB Single-Channel RAM

*[简体中文版](README.zh-CN.md)*

Measured Windows 11 configuration, troubleshooting fixes, and benchmarks for running **Qwen4-35B-A3B (`UD-IQ3_XXS` + MTP)** on a single **AMD Radeon RX 9070 XT 16GB (`gfx1201`)** with **32GB single-channel DDR5-6000 RAM** using **Strata `0.2.28` (`strata-q4-lite 0.1.75.1`, Windows HIP)**.

With the fixes documented here:
- **512K context (`k8v4` KV)**: **112.5 tok/s** short decode, **1,527.1 tok/s** prefill & **82.3 tok/s** decode at **404K tokens**, and **0.241 s** TTFT / **88.4 tok/s** decode on cached follow-up turns.
- **256K context (`int8` KV)**: **130.1–133.7 tok/s** short decode, **1,495–1,501 tok/s** prefill & **106–111 tok/s** decode at **177K–202K tokens**, **0.195 s** TTFT on cached 202K follow-ups.
- **128K context (`int8` KV)**: **117.1–130.0 tok/s** short decode, **2,244.9 tok/s** prefill & **113.7 tok/s** decode at **101K tokens**.
- **Cool & within stock VBIOS limits**: measured **56–57 °C** GPU temp, **191–209 W** GPU power.

---

## Test Platform

| Component | Spec |
|---|---|
| GPU | AMD Radeon RX 9070 XT, 16 GB (15.92 GiB VRAM, `gfx1201`), Adrenalin `26.10.1` |
| CPU | AMD Ryzen 7 9700X (8C / 16T, Zen 5, AVX-512) |
| RAM | 1 × 32 GB DDR5-6000 (single-channel, 31.66 GiB usable) |
| Storage | NVMe SSD (WD Blue SN5000 2TB) |
| OS | Windows 11 25H2 |
| Engine | Strata `0.2.28` (`strata-q4-lite 0.1.75.1`, `windows-x86_64-hip-rx9070`) |
| Model | `Qwen4-35B-A3B` Unsloth `UD-IQ3_XXS` + BF16 MTP (`mtp-rt`, `--spec 3`) |

> Note: Single-channel DDR5-6000 (~48 GB/s theoretical) is the main host bottleneck here, and 32 GB RAM limits safe context headroom to `512K` (`k8v4`). With 64 GB dual-channel RAM, `1M` (`1,048,576`) fits cleanly (~9.3 GiB `k8v4` / ~11.6 GiB `int8` KV + indexer).

---

## Critical Windows + RX 9070 XT Fixes

1. **Fix `0xC06D007E` delay-load crash (`hipblas.dll` / `libhipblaslt.dll` / `rocblas.dll`)**
   - `strata-q4-lite 0.1.75.1` puts those DLLs inside `<engine>\rocm\bin`, while generated configs leave `"lib_dirs": []`.
   - **Fix**: prepend `<STRATA_DATA_DIR>\components\shapes\q4_lite\engine\0.1.75.1-windows-x86_64-hip-rx9070\rocm\bin` to `PATH`.
2. **Fix Windows Virtual Commit Shrink & `MemoryError` (`47.7 GiB` ceiling)**
   - A fixed 16 GB `pagefile.sys` starved WDDM GPU allocation (`ExpertCache` dropped from ~6,000+ slots to 1,683 slots) and caused OOM crashes.
   - **Fix**: set Windows Virtual Memory to **System Managed** (`AutomaticManagedPagefile = $true`) and **reboot**.
3. **Fix `[pinned-memory-exhausted]` / `HIP 719` at `512K`**
   - At `512K`, `k8v4` KV pins `3.98 GiB`, leaving too little pinned headroom if the full expert arena tries to pin.
   - **Fix**: set `STRATA_ARENA_PIN_GIB=7` (caps pinned expert arena to ~7 GiB) and `--conversation-cache-mib 256`.
4. **Fix `hipModuleLoad` `0xC0000005` on long prompts (`256K` / `512K`)**
   - `--vram-reserve-mib 1280` + `STRATA_PREFILL_CPU_SHARE=0` + `STRATA_PREFILL_WARM=0` + `STRATA_ATTN_LANECELL=0` (prevents the default 1536 reserve + CPU prefill share crash and unlocks 2x RDNA4 prefill speed).
   - Keep `--kv-resident 20480` and `--prefill 3072` (for `256K`) or `--prefill 2048` (for `512K`); `--prefill 4096` triggers `hipModuleLoad` crashes above `128K` on this 16 GB card.
5. **Enable RDNA4 Matrix Cores & Tuning Table**
   - `STRATA_HIP_WMMA=1` + `STRATA_HIPBLASLT_TABLE=on` (`gfx1201-hipblaslt-100500.txt`).
   - `--pcie-frac 0.20` was A/B verified optimal over `0.10` and `0.30`.

---

## Measured Benchmarks

All runs: greedy sampling (`temperature=0.0`), `reasoning_effort=off`, `mtp-rt` (`--spec 3`).

### Context Profiles Comparison

| Profile | Ready | VRAM Expert Cache | Short Code (200 tok) | Long Context Prefill | Long Context Decode | Cached Follow-up |
|---|---:|---|---:|---|---|---|
| **512K (`k8v4`)** | 18.1 s | 5,633 slots (7.26 GiB) | **112.5 tok/s** | **404K**: **1,527.1 tok/s** (264.7 s) | **82.3 tok/s** | **0.241 s** TTFT / **88.4 tok/s** |
| **256K (`int8`)** | 15–18 s | 6,118 slots (7.89 GiB) | **130.1–133.7 tok/s** | **177K**: **1,501.4 tok/s** (117.8 s)<br>**202K** (`spec=4`): **1,495.0 tok/s** (135.2 s) | **106.4–111.0 tok/s** | **0.195 s** TTFT / **102.4 tok/s** |
| **128K (`int8`)** | 16.1 s | 6,077 slots (7.84 GiB) | **117.1–130.0 tok/s** | **101K**: **2,244.9 tok/s** (45.0 s) | **113.7 tok/s** | — |
| **UD-IQ4_XS 256K (`int8`)** | ~20 s | 4,382 slots (6.95 GiB) | **88.0 tok/s** | **43K**: **1,493.8 tok/s**<br>**188K**: **1,614.6 tok/s** (117.5 s) | **88.0–94.6 tok/s** | **1.197 s** total / **109.4 tok/s** |
| **UD-IQ4_XS 512K (`k8v4`)** | ~22 s | 4,174 slots (6.62 GiB) | **90.7 tok/s** | **352K**: **1,067.1 tok/s** (330.4 s) | **67.9 tok/s** | — |

> **UD-IQ4_XS on 32 GB RAM (`engine 0.1.76`, `STRATA_RAM_KEEP_GIB=0`, `STRATA_RESIDENT_HEADROOM_GIB=2`, `STRATA_ARENA_PIN_GIB=7`)**: Without overriding `STRATA_RAM_KEEP_GIB` (default `7`), the `23.25 GiB` expert arena falls back to unbuffered SSD reads (`47.0 tok/s` short / `39.5 tok/s` at 43K). Overriding `STRATA_RAM_KEEP_GIB=0` + `STRATA_ARENA_PIN_GIB=7` keeps the arena in RAM + Windows commit (`7.8 GiB` commit left at `256K`, `6.0 GiB` commit left at `512K`), lifting throughput to **88–109.4 tok/s** at `256K` (`49 °C`, `138 W`) and **67.9 tok/s** at `352K` (`55 °C`, `217 W`). If ModelScope's GGUF hash differs from Strata's pinned HF hash, fetch from ModelScope and pass `--gguf-dir` via `strata install` (`STRATA_INSTALL_DIR=<STRATA_HOME>\terminal\current`).

### `--pcie-frac` A/B Sweep (on `512K` preset)

| `--pcie-frac` | Short Code | Short Explain | 101K Prefill | 101K Decode | 101K Cached Decode |
|---|---:|---:|---:|---:|---:|
| `0.10` | 112.9 tok/s | 116.8 tok/s | 1,363.4 tok/s | 88.3 tok/s | 88.5 tok/s |
| **`0.20` (Best)** | 112.5 tok/s | 111.2 tok/s | **1,359.4 tok/s** | **99.2 tok/s** | **96.0 tok/s** |
| `0.30` | 113.5 tok/s | 110.8 tok/s | 1,138.1 tok/s (-14.5 s) | 94.4 tok/s | 104.2 tok/s |

---

## Files in This Repo

- [`README.zh-CN.md`](README.zh-CN.md): Full Chinese guide, troubleshooting story, and 64 GB / 1M upgrade math.
- [`configs/qwen4-iq3_xxs-512k.json`](configs/qwen4-iq3_xxs-512k.json): Sanitized `512K` (`k8v4`) config template.
- [`configs/qwen4-iq3_xxs-256k.json`](configs/qwen4-iq3_xxs-256k.json): Sanitized `256K` (`int8`) config template.
- [`configs/qwen4-iq3_xxs-128k.json`](configs/qwen4-iq3_xxs-128k.json): Sanitized `128K` (`int8`) config template.
- [`configs/qwen4-iq4_xs-256k.json`](configs/qwen4-iq4_xs-256k.json): Sanitized `UD-IQ4_XS` `256K` (`int8`) higher-quality Q4 config template.
- [`configs/qwen4-iq4_xs-512k.json`](configs/qwen4-iq4_xs-512k.json): Sanitized `UD-IQ4_XS` `512K` (`k8v4`) config template.
- [`scripts/Start-AI.cmd`](scripts/Start-AI.cmd): Unified Windows CMD menu launcher (`IQ3_XXS` `512K/256K/128K/256K+Vision`, `IQ4_XS` `256K/512K` on port `2500`, dynamic `rocm\bin` discovery, `STRATA_NO_ACQUIRE=1`, optional ComfyUI/LM Studio shortcuts, status, and stop).
