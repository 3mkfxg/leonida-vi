# Leonida VI Launcher

A Windows **Xbox Series X|S (`scarlett`) GDK compatibility layer** and launcher for running the leaked *Grand Theft Auto VI* Xbox build (`game_scarlett_master.exe`) on PC, built on top of [`Lesloo/longroad`](https://github.com/Lesloo/longroad) with an integrated **F4 Leonida Trainer**, **NVIDIA Streamline DLSS + Multi-Frame Generation (2x–6x)**, **F11 borderless fullscreen**, and **Low-RAM (`Series S`)** mode.

> **Disclaimer:** This repository contains **only** the open-source compatibility layer, shader recompiler, HLE runtime, and launcher scripts. No copyrighted game files, keys, `rpf9` archives, or executables are hosted or distributed here.

---

## Status & Features

| Component | Status | Notes |
| :--- | :--- | :--- |
| **GDK / `xgameruntime` HLE** | Working | Implements Xbox Scarlett system, storage, audio, input, and lifecycle APIs (`longroad-hle`). |
| **`d3d12_xs` Translation** | Working | Translates Xbox D3D12 command lists, descriptors, and memory to PC Direct3D 12 (`longroad-gpu`). |
| **RDNA2 Shader Recompiler** | Working | Translates Xbox DXIL/RDNA2 shaders to PC Shader Model 6.6 (`longroad-shader`). |
| **DLSS & Multi-FrameGen (2x–6x)** | Working | Integrated NVIDIA Streamline upscaling (`Auto`, `Quality`, `Balanced`, `Performance`, `DLAA`) and `2x`–`6x` Frame Generation on RTX 40/50 GPUs. |
| **F11 Borderless Fullscreen** | Working | Press `F11` anytime in-game to toggle borderless fullscreen / windowed mode (`lifecycle.rs`). |
| **Low-RAM Profile (`Series S`)** | Working | Optional `-Console SeriesS` checkbox in the launcher (~6 GB lower RAM footprint). |
| **F4 Leonida Trainer** | Working | Built-in `leonida-menu` overlay (`F4`) with vehicle spawner (including `stockade`), vehicle repair/flip/god/tracker removal, teleport to map waypoint, player god/wanted/cash, and infinite sticky bombs. |

---

## Launcher Controls & Hotkeys

- **Main Launcher (`Launcher.cmd`)**
  - **DLSS:** `Auto`, `Quality`, `Balanced`, `Performance`, `DLAA`, `Off`
  - **Frame Gen:** `Off`, `2x`, `3x`, `4x`, `5x`, `6x`
  - **Frame cap:** `10` – `1000` FPS
  - **Cheats (F4 menu):** Enables/disables the in-game `F4` trainer (`LEONIDA_GAME_ACTIONS=1`)
  - **Low RAM (Series S):** Switches console memory profile from `SeriesX` to `SeriesS`
- **In-Game Hotkeys**
  - **`F1`**: Open/close renderer & DLSS/FrameGen live settings menu
  - **`F4`**: Open/close **Leonida** trainer menu
  - **`F11`**: Toggle borderless fullscreen

---

## Building from Source

### Prerequisites
- Windows 11 with a Direct3D 12 Shader Model 6.6 capable GPU and current drivers
- [Rust toolchain](https://rustup.rs/) + MSVC Build Tools + Windows 10/11 SDK
- Optional: NVIDIA Streamline SDK (`deps/streamline`) for DLSS & Frame Generation

### Build
```powershell
cargo build --locked --release -p longroad --features mimalloc
```

### Run
1. Configure `game_dir` in `longroad.toml` to point to your own local copy of `game_scarlett_master.exe`.
2. Double-click `Launcher.cmd` (or run `.\scripts\play-longroad.ps1`).

---

## Performance & Test System

All builds, DLSS/Multi-Frame Generation modes, and F4 trainer features were tested on the following PC:

- **CPU:** AMD Ryzen 7 7800X3D (8-Core)
- **GPU:** NVIDIA GeForce RTX 5060 Ti (16 GB VRAM)
- **RAM:** 32 GB (31 GB usable)
- **OS:** Microsoft Windows 11 Pro

### Observed Frame Rates (1440p)
- **Base / DLSS Upscaled:** ~25–30 FPS average
- **With DLSS + 2x Frame Generation:** ~57 FPS average (`28.5` base -> `57.0` FG)
- **With DLSS Performance + Multi-Frame Generation (`5x` / `6x`):** 60–130+ FPS perceived output depending on scene density and frame cap

> [!IMPORTANT]
> ### Let the "Warming up" Window Finish First
> On your first launch (or after a new build / GPU driver update), the **Warming up** window translates **25,774** game shaders and pre-builds **89,136** GPU pipelines. **This takes around 5–6 minutes — let it finish before playing.** Doing this upfront eliminates in-game shader compilation stutters and freezes. Progress is saved automatically if you stop it early, and subsequent launches skip straight into the game.

---

## Credits
- [`Lesloo/longroad`](https://github.com/Lesloo/longroad) — Core Xbox Scarlett HLE, `d3d12_xs` host, shader recompiler, and launcher foundation
- [`modpapi/scripthook-vi`](https://github.com/modpapi/scripthook-vi) — Build `1.0.2.1` native database (`natives_full.hpp`, `weapons.tsv`, `vehicles.tsv`)
- `leonida-menu` (`VIctory` project) — In-game F4 trainer overlay and game-action hooks
