# Starts the title with the settings Longroad is played with (README.md, "How to run it").
#   scripts\play.ps1 -Exe <path of your own copy's executable>
# -Safe         without the newer, faster ways (the first thing to try when something is wrong)
# -RayTracing   the title's own ray-traced indirect light: lit interiors, about a third slower
# -Build        target\diag (the default, the build all measurements are of) or target\release
# -More         other settings: -More @{LONGROAD_PANEL='1'}
# Run it from a normal window, not as administrator: the driver then keeps its shader cache elsewhere.
param(
    [Parameter(Mandatory)][string]$Exe,
    [switch]$Safe,
    [switch]$RayTracing,
    [ValidateSet('diag', 'release')][string]$Build = 'diag',
    [hashtable]$More = @{}
)
$settings = @{
    LONGROAD_TEXTURE_NO_WAIT = '1'; LONGROAD_RELAY = '2'; LONGROAD_WIDE_BACK = '1'; LONGROAD_CARD_REHASH_RUNS = '1'
    LONGROAD_JOIN_COPIES = '1'; LONGROAD_INDIRECT_WINDOW = '1'; LONGROAD_RELAY_COPY = '1'; LONGROAD_CARD_STEPS = '2'
    LONGROAD_INDIRECT_BATCH = '2'; LONGROAD_MAP_THREADS = '1'; LONGROAD_TITLE_PRIORITIES = '0'; LONGROAD_CARD_AWAKE = '1'
    LONGROAD_SHOW_AFTER = '1'; LONGROAD_AMBIENT = '0.8'; LONGROAD_D3D12_DRED = 'light'; LONGROAD_SKIP_PIPELINES = 'none'
}
if ($Safe) {
    $settings.LONGROAD_UNDER_WIDE = '0'; $settings.LONGROAD_LAND_ECHO = '0'
} else {
    $settings.LONGROAD_THIN = '1'; $settings.LONGROAD_JOIN_PARTS = '8'; $settings.LONGROAD_UPLOAD_AHEAD = '1'
}
if ($RayTracing) { $settings.LONGROAD_BVH_BUILDER = '1' }
foreach ($k in $More.Keys) { $settings[$k] = $More[$k] }

$longroad = Join-Path $PSScriptRoot "..\target\$Build\longroad.exe"
if (-not (Test-Path $longroad)) { Write-Host "No $longroad. Build it first (README.md)."; return }
if (-not (Test-Path $Exe)) { Write-Host "No $Exe."; return }
# (Other settings left over in this window go; where your files are stays.)
$paths = 'LONGROAD_CONFIG', 'LONGROAD_GAME_DIR', 'LONGROAD_CACHE_DIR', 'LONGROAD_DATA_DIR'
Get-ChildItem Env:LONGROAD_* | Where-Object { $_.Name -notin $paths } | ForEach-Object { Remove-Item "Env:$($_.Name)" }
foreach ($k in $settings.Keys) { Set-Item "Env:$k" $settings[$k] }
$Exe = (Resolve-Path $Exe).Path
Push-Location (Join-Path $PSScriptRoot '..')   # longroad.toml is looked for here
try { & $longroad run $Exe --execute } finally { Pop-Location }
