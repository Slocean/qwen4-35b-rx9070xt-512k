# AMD RX 9070 XT 16GB + 32GB 单通道内存跑 Qwen4-35B-A3B（512K / 256K / 128K 实测调优）

*[English version](README.md)*

本仓库记录了一套在 **Windows 11 + AMD Radeon RX 9070 XT 16GB（`gfx1201`）+ Ryzen 7 9700X + 32GB 单通道 DDR5-6000** 主机上，使用 **Strata `0.2.28`（`strata-q4-lite 0.1.75.1`，Windows HIP）** 稳定运行 **Qwen4-35B-A3B（Unsloth `UD-IQ3_XXS` + MTP）** 的完整配置、踩坑修复与真机压测数据。

针对编程 Agent 频繁触发上下文压缩的痛点，重点打磨出了 **512K（`k8v4` KV）稳态档位**：
- **512K 编程长上下文档**：短代码 **`112.5 tok/s`**；**404K（404,197 tokens）** 长文 **`1,527.1 tok/s`** 读取、**`82.3 tok/s`** 生成；多轮复用缓存时 **首字仅 `0.241 s`**、**`88.4 tok/s`** 生成。
- **256K 均衡稳态档**：短对话 **`130.1–133.7 tok/s`**；**177K–202K** 长文 **`1,495–1,501 tok/s`** 读取、**`106.4–111.0 tok/s`** 生成；续聊 **首字 `0.195 s`**。
- **128K 极速省内存档**：短对话 **`117.1–130.0 tok/s`**；**101K** 长文 **`2,244.9 tok/s`** 读取（45 秒读完 10 万 token）、**`113.7 tok/s`** 生成。
- **硬件健康运行**：全程默认原厂功耗/温控限制内，满载压测 GPU 温度仅 **`56–57 °C`**、功耗 **`191–209 W`**。

---

## 测试平台

| 项目 | 配置 |
|---|---|
| 显卡 | AMD Radeon RX 9070 XT，16 GB（可用 15.92 GiB，RDNA4 / `gfx1201`），驱动 Adrenalin `26.10.1` |
| CPU | AMD Ryzen 7 9700X（8 核 16 线程，Zen 5，支持 AVX-512） |
| 内存 | 1 × 32 GB DDR5-6000（**单通道**，可用 31.66 GiB） |
| 硬盘 | NVMe SSD（WD Blue SN5000 2TB） |
| 系统 | Windows 11 25H2 |
| 引擎 | Strata `0.2.28`（Terminal `0.1.75.2` + `strata-q4-lite 0.1.75.1 windows-x86_64-hip-rx9070`） |
| 模型 | `Qwen4-35B-A3B` Unsloth `UD-IQ3_XXS` + BF16 MTP sidecar（`mtp-rt`，`--spec 3`） |

> 注：受限于 32GB 单通道物理内存，`512K` 是兼顾不换页稳定的实用天花板（跑满时物理内存占用约 `29.67 / 31.66 GiB`，建议跑 `512K` 时不要同时开 ComfyUI 或大量占内存的软件）。如果升级到 **64GB 双通道内存**，可直接解锁原生 **1M（1,048,576 tokens）** 上下文。

---

## Windows + RX 9070 XT 关键避坑清单

1. **修复启动 `0xC06D007E` 崩溃（延迟加载 DLL 缺失）**
   - `strata-q4-lite 0.1.75.1` 的 `hipblas.dll`、`libhipblaslt.dll`、`rocblas.dll` 位于引擎子目录 `rocm\bin` 下，但生成配置里的 `"lib_dirs"` 为空 `[]`。
   - **解决**：将 `<STRATA_DATA_DIR>\components\shapes\q4_lite\engine\0.1.75.1-windows-x86_64-hip-rx9070\rocm\bin` 加入用户或启动脚本的 `PATH`。
2. **修复 Windows 虚拟内存固定过小导致的槽位缩水与 OOM 崩溃**
   - 固定 16 GB 分页文件会导致系统提交上限卡在 `47.7 GiB`，`ExpertCache` 被迫从 6,000+ 槽缩水到 1,683 槽（空着 8 GB 显存用不上），甚至触发 `Resource-Exhaustion-Detector (ID 2004)` 和 `MemoryError`。
   - **解决**：在管理员 PowerShell 运行一次并将电脑**重启生效**：
     ```powershell
     Set-CimInstance -Query "SELECT * FROM Win32_ComputerSystem" -Property @{AutomaticManagedPagefile=$true}
     ```
3. **绕开 `512K` 加载时的 `[pinned-memory-exhausted]` / `HIP 719`**
   - `512K` 下 `k8v4` KV 需要锁页 `3.98 GiB`，若引擎再把近 10 GiB 专家区全锁页，会顶穿 Windows WDDM 锁页上限。
   - **解决**：设置环境变量 **`STRATA_ARENA_PIN_GIB=7`**，配合 **`--conversation-cache-mib 256`**。
4. **绕开 `256K` / `512K` 长文 `hipModuleLoad` `0xC0000005` 崩溃**
   - 必加：`--vram-reserve-mib 1280` + `STRATA_PREFILL_CPU_SHARE=0` + `STRATA_PREFILL_WARM=0` + `STRATA_ATTN_LANECELL=0`（规避默认 1536 保留冲突，同时开启 RDNA4 2x Prefill 提速）。
   - 控制分块与常驻 KV 环：`--kv-resident 20480`，`256K` 配 `--prefill 3072`、`512K` 配 `--prefill 2048`（在 16GB 显存 + 256K/512K 布局下，`--prefill 4096` 会在 100K 长文时触发 Tensile `hipModuleLoad` 崩溃）。
5. **开启 RDNA4 矩阵核心与调优表**
   - `STRATA_HIP_WMMA=1`（开启矩阵核心长文注意力）+ `STRATA_HIPBLASLT_TABLE=on`（启用自带 `gfx1201-hipblaslt-100500.txt`）。
   - 实测 `--pcie-frac 0.20` 为当前平台最优值。

---

## 实测数据汇总

所有测试均使用贪心采样（`temperature=0.0`）、`reasoning_effort=off`、`mtp-rt`（`--spec 3`）。

### 1. 三档上下文配置对比

| 档位 | 就绪时间 | 显存专家缓存 | 短代码生成 (200 tok) | 长文 Prefill | 长文 Decode | 续聊缓存命中 |
|---|---:|---|---:|---|---|---|
| **512K (`k8v4`)** | 18.1 s | 5,633 槽 (7.26 GiB) | **112.5 tok/s** | **404K**：**1,527.1 tok/s**（264.7 s） | **82.3 tok/s** | **0.241 s** 首字 / **88.4 tok/s** |
| **256K (`int8`)** | 15–18 s | 6,118 槽 (7.89 GiB) | **130.1–133.7 tok/s** | **177K**：**1,501.4 tok/s**（117.8 s）<br>**202K** (`spec=4`)：**1,495.0 tok/s**（135.2 s） | **106.4–111.0 tok/s** | **0.195 s** 首字 / **102.4 tok/s** |
| **128K (`int8`)** | 16.1 s | 6,077 槽 (7.84 GiB) | **117.1–130.0 tok/s** | **101K**：**2,244.9 tok/s**（45.0 s） | **113.7 tok/s** | — |
| **UD-IQ4_XS 256K (`int8`)** | ~20 s | 4,382 槽 (6.95 GiB) | **88.0 tok/s** | **43K**：**1,493.8 tok/s**<br>**188K**：**1,614.6 tok/s**（117.5 s） | **88.0–94.6 tok/s** | **1.197 s** 全程 / **109.4 tok/s** |
| **UD-IQ4_XS 512K (`k8v4`)** | ~22 s | 4,174 槽 (6.62 GiB) | **90.7 tok/s** | **352K**：**1,067.1 tok/s**（330.4 s） | **67.9 tok/s** | — |

> **32GB 内存升级 `UD-IQ4_XS`（更高精度 Q4，引擎 `0.1.76`）关键调优**：`UD-IQ4_XS` 的专家区需要 `23.25 GiB`，默认 `STRATA_RAM_KEEP_GIB=7` 会拒绝分配内存区而退回到 SSD 无缓冲直读（仅 `47.0 tok/s` 短程 / `39.5 tok/s` 43K）。显式配置 **`STRATA_RAM_KEEP_GIB=0` + `STRATA_RESIDENT_HEADROOM_GIB=2` + `STRATA_ARENA_PIN_GIB=7`** 后，即可把专家区保留在内存+虚拟内存提交中（`256K` 剩余 `7.8 GiB` Commit，稳健无警告；`512K` 剩余 `6.0 GiB` Commit，建议后台少开大软件），`256K` 全程实测 **`88.0–109.4 tok/s`**、`352K` 仍达 **`67.9 tok/s`**（温度 `49–55 °C`）。若 ModelScope 仓库更新导致与旧版固定哈希不一致，可通过 `strata install --gguf-dir`（设 `STRATA_INSTALL_DIR=<STRATA_HOME>\terminal\current`）直接导入已校验的本地 GGUF。

### 2. `512K` 下 `--pcie-frac` 同场 A/B 对比

| `--pcie-frac` | 短代码 Decode | 短解释 Decode | 101K 首轮 Prefill | 101K 首轮 Decode | 101K 续聊缓存 Decode |
|---|---:|---:|---:|---:|---:|
| `0.10` | 112.9 tok/s | 116.8 tok/s | 1,363.4 tok/s | 88.3 tok/s | 88.5 tok/s |
| **`0.20`（最优）** | 112.5 tok/s | 111.2 tok/s | **1,359.4 tok/s** | **99.2 tok/s** | **96.0 tok/s** |
| `0.30` | 113.5 tok/s | 110.8 tok/s | 1,138.1 tok/s（慢 14.5 s） | 94.4 tok/s | 104.2 tok/s |

---

## 64GB 双通道内存升级 1M 上下文核算

`Qwen4-35B-A3B` 原生支持 `1,048,576`（1M）上下文（无需 rope scaling）。依据 Strata `qwen4_fit.py` 公式：
- **1M + `k8v4`**：KV（`7.97 GiB`）+ 稀疏索引器（`1.25 GiB`）+ GDN（`~0.06 GiB`）≈ **`9.28 GiB`**
- **1M + `int8`**：KV（`10.31 GiB`）+ 稀疏索引器（`1.25 GiB`）+ GDN（`~0.06 GiB`）≈ **`11.62 GiB`**

加上专家区（`13.20 GiB`）与系统常规占用（约 `10–12 GiB`），总占用约 **`33–37 GiB`**。升级到 **64GB 双通道** 后不仅有近 30 GiB 裕度稳跑 **1M**，带宽翻倍也能大幅减轻超长上下文流式读写对解码速度的拖累。

---

## 仓库文件说明

- [`configs/qwen4-iq3_xxs-512k.json`](configs/qwen4-iq3_xxs-512k.json)：`512K`（`k8v4`）脱敏配置模板
- [`configs/qwen4-iq3_xxs-256k.json`](configs/qwen4-iq3_xxs-256k.json)：`256K`（`int8`）脱敏配置模板
- [`configs/qwen4-iq3_xxs-128k.json`](configs/qwen4-iq3_xxs-128k.json)：`128K`（`int8`）脱敏配置模板
- [`configs/qwen4-iq4_xs-256k.json`](configs/qwen4-iq4_xs-256k.json)：`UD-IQ4_XS` 更高精度 Q4 `256K`（`int8`）脱敏配置模板
- [`configs/qwen4-iq4_xs-512k.json`](configs/qwen4-iq4_xs-512k.json)：`UD-IQ4_XS` 更高精度 Q4 `512K`（`k8v4`）脱敏配置模板
- [`scripts/Start-AI.cmd`](scripts/Start-AI.cmd)：Windows 交互式数字菜单启动脚本（保留 `IQ3_XXS` `[1]~[4]`、ComfyUI/LM Studio、状态/停止，并新增 `UD-IQ4_XS` `[9]` `256K` / `[10]` `512K`、动态匹配新版引擎 `rocm\bin`、开启 `STRATA_NO_ACQUIRE=1` 与 `2500` 端口）
