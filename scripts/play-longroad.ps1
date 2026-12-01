# Starts the game with hardware DXR ray tracing and the settings it was measured with,
# through this tree's scripts\launch.ps1 (Series X profile, 2560x1440, DLSS Quality by default; its F1 menu
# works as usual). Build first:  cargo build --release -p longroad --features mimalloc
# Usage: .\scripts\play-longroad.ps1 -Exe <path to game_scarlett_master.exe> [-Build release|diag] [-Preload] [-NoRt]
# -NoRt: the same settings without ray tracing (the title's own stand-in light, launch.ps1's LONGROAD_AMBIENT);
# without it, an RT-off run had to go through launch.ps1 alone and missed everything below (PortWatch Lab,
# 2026-12-01: an RTX 4080 at 14.6 fps RT off against 18.9 RT on).
param([Parameter(Mandatory)][string]$Exe, [string]$Build = 'release', [switch]$Preload, [switch]$NoRt)
$more = @{
    # Our threads and the driver's on the processor die the title does not use, with 6 list translators
    # (after KyleS98/VIctory-Neo's LONGROAD_OWN_CPUS). Measured on a Ryzen 9 5950X; on a one-die CPU leave both out.
    LONGROAD_OTHER_LLC = '1'; LONGROAD_THIN_THREADS = '6'
    # Guarded textures nothing wrote are hashed every 64th frame, not every 8th.
    LONGROAD_TEXTURE_HASH_EVERY = '64'
    # Prepare the next submission while the last is sent.
    LONGROAD_SUBMIT_SPLIT = '1'; LONGROAD_OFF_LINE = '1'
    # The title's write faults handled beside the guards (this tree's switches; if white screens appear, remove).
    LONGROAD_FAULT_UNLOCKED = '1'; LONGROAD_STORE_BESIDE = '1'; LONGROAD_COPY_BESIDE = '1'
    # Texture streaming for cards over 12 GB, no slot eviction (pop-in over freezes).
    LONGROAD_TEXSPK_PASS_MS = '16'; LONGROAD_TEXTURE_CATCHUP = '1'; LONGROAD_TEXTURE_STAGE_MS = '24'
    LONGROAD_TEXTURE_ROOM_PERCENT = '90'; LONGROAD_SLOT_EVICT = '0'
    # Pipelines: wait at most 30 ms for one, 12 makers at normal priority; the card not kept awake.
    LONGROAD_PIPELINE_WAIT_MS = '30'; LONGROAD_PIPELINE_LOWEST = '0'; LONGROAD_PIPELINE_WORKERS = '12'; LONGROAD_PIPELINE_SLOW = '0'
    LONGROAD_CARD_AWAKE = '0'; LONGROAD_PASSES_HOT = '1'; LONGROAD_HELPER_PRIORITY = '1'
    # Water tiles with local lights (a car's own lights) lit as plain water tiles, as foxhound does: with it off
    # the shallows and banks beside water near the car went black.
    LONGROAD_WATER_LOCAL_PLAIN = '1'
}
if (-not $NoRt) {
    # Hardware ray tracing (dakisback2's hwrt.rs): the title's own ray-traced light, no stand-in ambient light.
    $more.LONGROAD_HW_RT = '1'; $more.LONGROAD_AMBIENT = '0'
}
# Frames capped at 30: the title steps its world by at least 1/30 s a frame, so uncapped (launch's default) the
# game ran fast above 30 fps (1.7x at 50 fps indoors). Frames slower than that are not held back.
& (Join-Path $PSScriptRoot 'launch.ps1') -Exe $Exe -Build $Build -Fps 30 -More $more -Preload:$Preload -NoFrameGenReady
