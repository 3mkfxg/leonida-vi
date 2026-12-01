# longroad

Runs your own Xbox Series copy of GTA VI on a Windows PC: hardware ray tracing on NVIDIA RTX cards, DLSS, and
the game's own 30 frames a second.

> No game files are in this repository, and none are ever accepted. You need your own dump of the game
> (the folder with `game_scarlett_master.exe`).

## What you need

- Windows 10 or 11 and an NVIDIA RTX graphics card. 12 GB of video memory or more for ray tracing at the
  Series X profile; with less, start with `-NoRt`.
- 32 GB of RAM or more: the game and the layer together use 24 to 30 GB.
- [Rust](https://rustup.rs) (the version is pinned in `rust-toolchain.toml`) and the
  [Visual Studio C++ Build Tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/).
- Your own dump of the game.

## Quick start

1. Build (a few minutes the first time):

   ```powershell
   cargo build --release --locked -p longroad --features mimalloc
   ```

2. For DLSS, fetch NVIDIA's files once (from NVIDIA, about 70 MB): double-click `Get-NVIDIA-DLSS.cmd`.
   Without them the game runs with its own upscaling.

3. Play:

   ```powershell
   .\scripts\play-longroad.ps1 -Exe "D:\YourDump\game_scarlett_master.exe"
   ```

The first start compiles the game's shaders for several minutes, and the picture can stay black while it
does. Later starts are quick. `-Preload` does all of it up front.

| Switch | What it does |
| --- | --- |
| `-NoRt` | Ray tracing off: the game's own stand-in light, a little faster |
| `-Preload` | Compiles every shader before the game starts |
| `-Build diag` | Starts the diagnostics build, building it first if needed (slower; for bug reports) |

In the game, **F1** opens the settings menu (DLSS, frame cap, console profile, ...) and **F3** the stats
panel. The window title shows the build, ray tracing on or off, and the fps; keep it in your screenshots.

Frames are capped at 30, the rate the game is made for: above it the game world runs too fast.

## More settings

`scripts\launch.ps1` lists every option (Series S profile, resolution, DLSS mode, frame generation). Any
`LONGROAD_...` switch can be added with `-More @{LONGROAD_NAME='value'}`; each one is described in a comment
where the code reads it. `docs\` explains how the layer works, DLSS, ray tracing and Windows memory.

## Reporting a problem

[Open an issue](https://github.com/Lesloo/longroad/issues/new/choose). Please give your graphics card and
its video memory, CPU, RAM, the command you started with, a screenshot with the window title showing, and
the newest log from `%LOCALAPPDATA%\longroad\logs` (paste `%LOCALAPPDATA%` into File Explorer's address
bar).

## License

GPL-3.0-or-later (`LICENSE`). longroad is a modified version of GPL-3.0 software; `NOTICE.md` names the
projects and people whose work it is built on.
