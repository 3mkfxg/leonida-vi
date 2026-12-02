# Optional: shows "Playing <your Discord app's name>" with a card in Discord while the game (longroad.exe) runs.
# Started by the launcher (scripts\launcher.ps1). Does nothing unless %LOCALAPPDATA%\longroad\discord.json holds
# your own Discord application's ID, e.g.
#   { "client_id": "<your application's ID>", "details": "On PC", "large_image": "<an art asset of your app>",
#     "large_text": "<its tooltip>" }
# Talks only to the Discord app on this PC, through its local pipe (\\.\pipe\discord-ipc-N).
# Usage: discord-presence.ps1 -Mode "dev build" [-Test]
param([string]$Mode = '', [switch]$Test)
$ErrorActionPreference = 'Stop'

$configPath = Join-Path $env:LOCALAPPDATA 'longroad\discord.json'
if (-not (Test-Path $configPath)) { exit 0 }
$config = Get-Content $configPath -Raw | ConvertFrom-Json
if (-not $config.client_id -or $config.client_id -notmatch '^\d{15,22}$') { exit 0 }

function Open-DiscordPipe {
    foreach ($i in 0..9) {
        $pipe = New-Object System.IO.Pipes.NamedPipeClientStream('.', "discord-ipc-$i", [System.IO.Pipes.PipeDirection]::InOut)
        try { $pipe.Connect(300); return $pipe } catch { $pipe.Dispose() }
    }
    return $null
}

function Send-Frame($pipe, [int]$op, $payload) {
    $json = [System.Text.Encoding]::UTF8.GetBytes(($payload | ConvertTo-Json -Depth 8 -Compress))
    $head = [BitConverter]::GetBytes($op) + [BitConverter]::GetBytes([int]$json.Length)
    $pipe.Write($head, 0, 8); $pipe.Write($json, 0, $json.Length); $pipe.Flush()
}

function Read-Frame($pipe) {
    $head = New-Object byte[] 8; $got = 0
    while ($got -lt 8) { $n = $pipe.Read($head, $got, 8 - $got); if ($n -le 0) { return $null }; $got += $n }
    $len = [BitConverter]::ToInt32($head, 4); $body = New-Object byte[] $len; $got = 0
    while ($got -lt $len) { $n = $pipe.Read($body, $got, $len - $got); if ($n -le 0) { return $null }; $got += $n }
    [System.Text.Encoding]::UTF8.GetString($body) | ConvertFrom-Json
}

# Wait for the game to start (up to two minutes), unless testing.
$game = $null
$deadline = (Get-Date).AddMinutes(2)
while (-not $Test -and -not $game -and (Get-Date) -lt $deadline) {
    $game = Get-Process longroad, victory -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $game) { Start-Sleep -Seconds 2 }
}
if (-not $Test -and -not $game) { exit 0 }

$pipe = Open-DiscordPipe
if (-not $pipe) { if ($Test) { 'Discord is not running (no local pipe).' }; exit 0 }
try {
    Send-Frame $pipe 0 @{ v = 1; client_id = "$($config.client_id)" }
    $ready = Read-Frame $pipe
    if (-not $ready -or $ready.evt -ne 'READY') {
        if ($Test) { "Discord refused the application ID: $($ready | ConvertTo-Json -Compress)" }
        exit 0
    }
    $activity = @{
        details = if ($config.details) { "$($config.details)" } else { 'On PC through longroad' }
        state = if ($Mode) { "$Mode" } else { 'Playing' }
        timestamps = @{ start = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }
    }
    if ($config.large_image) {
        $activity.assets = @{ large_image = "$($config.large_image)"; large_text = "$($config.large_text)" }
    }
    $holder = if ($game) { $game.Id } else { $PID }
    Send-Frame $pipe 1 @{ cmd = 'SET_ACTIVITY'; args = @{ pid = $holder; activity = $activity }; nonce = [guid]::NewGuid().ToString() }
    $answer = Read-Frame $pipe
    if ($Test) {
        "Discord says: $($answer.evt) $($answer.data | ConvertTo-Json -Compress -Depth 4)"
        Start-Sleep -Seconds 15
        exit 0
    }
    # Keep the connection while the game runs; closing it clears the card.
    while (Get-Process -Id $game.Id -ErrorAction SilentlyContinue) { Start-Sleep -Seconds 5 }
} finally {
    $pipe.Dispose()
}
