<#
.SYNOPSIS
    The warm-up ("preload") in a window of its own: what it is doing, how far it is, how long it has taken and
    about how long is left. launch.ps1 opens it for -Preload (and the F1 menu's PRELOAD SHADERS); it can also be
    run by itself.

.DESCRIPTION
    The warm-up runs `longroad preload <game folder>` with the settings it was started with, in three stages:
      1. every shader of the game is translated for this PC (a minute or two, mostly the processor);
      2. the pipelines the game made in earlier runs on this PC are built and kept by the graphics driver
         (the long one: 15-20 minutes for the whole game on a fast PC);
      3. those the game needs while it loads are stored where it loads them from at the start (seconds).
    What is done is kept: stopped halfway, the next warm-up goes on from there. A new build or a new graphics
    driver needs a new warm-up.
    Stage 2 can only build pipelines this PC has seen: on a new install there are none yet. Play once (the game
    writes down every pipeline it makes), then warm up again.

    Exit code: 0 when the game should start after it, 2 when the window was closed without starting it.

.PARAMETER Exe
    longroad.exe.
.PARAMETER GameDir
    The game's folder (the one holding game_scarlett_master.exe).
.PARAMETER Log
    A file that gets every line the warm-up prints.
.PARAMETER Replay
    For testing the window: lines read from this file instead of a real warm-up (-ReplayMs between them).
#>
param(
    [string]$Exe,
    [string]$GameDir,
    [string]$Log,
    [string]$Replay,
    [int]$ReplayMs = 20
)
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
if (-not ('LongroadPreloadRun' -as [type])) { Add-Type -TypeDefinition @'
using System;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.IO;
using System.Threading;
// The warm-up process (or a replayed file), its lines in a queue the window takes from on its own thread.
public class LongroadPreloadRun {
    public readonly ConcurrentQueue<string> Lines = new ConcurrentQueue<string>();
    public volatile bool Ended;
    public volatile int ExitCode = -1;
    Process process;
    public void Start(string exe, string gameDir) {
        var info = new ProcessStartInfo(exe, "preload \"" + gameDir + "\"");
        info.UseShellExecute = false; info.CreateNoWindow = true;
        info.RedirectStandardOutput = true; info.RedirectStandardError = true;
        info.WorkingDirectory = Path.GetDirectoryName(exe);
        process = new Process(); process.StartInfo = info; process.EnableRaisingEvents = true;
        process.OutputDataReceived += (s, e) => { if (e.Data != null) Lines.Enqueue(e.Data); };
        process.ErrorDataReceived += (s, e) => { if (e.Data != null) Lines.Enqueue(e.Data); };
        process.Exited += (s, e) => { try { process.WaitForExit(); ExitCode = process.ExitCode; } catch { } Ended = true; };
        process.Start(); process.BeginOutputReadLine(); process.BeginErrorReadLine();
    }
    public void Replay(string file, int ms) {
        var t = new Thread(() => {
            foreach (var l in File.ReadAllLines(file)) { Lines.Enqueue(l); Thread.Sleep(ms); }
            ExitCode = 0; Ended = true;
        });
        t.IsBackground = true; t.Start();
    }
    public void Stop() {
        try { if (process != null && !process.HasExited) { process.Kill(); } } catch { }
        // The warm-up starts helper processes of its own (one per pipeline batch): those go with it.
        try {
            foreach (var p in Process.GetProcessesByName(Path.GetFileNameWithoutExtension(process == null ? "" : process.StartInfo.FileName))) {
                try { if (p.StartTime >= process.StartTime) p.Kill(); } catch { }
            }
        } catch { }
    }
}
'@ }

# ---- What the warm-up says, and what it means --------------------------------------------------------------
$cacheDir = if ($env:LONGROAD_CACHE_DIR) { $env:LONGROAD_CACHE_DIR } else { Join-Path $env:LOCALAPPDATA 'longroad\cache' }
$memo = Join-Path $cacheDir 'preload-shaders.txt'   # how many shaders the last warm-up translated (stage 1 has no total)
$shaderGuess = 26000
try { if (Test-Path $memo) { $shaderGuess = [int](Get-Content $memo -TotalCount 1) } } catch { }
$stages = @(
    @{ Name = '1  Translating the game''s shaders'; Total = $shaderGuess; Done = 0; Seconds = 0; Guess = $true; State = 'waiting' }
    @{ Name = '2  Building the pipelines this PC has seen'; Total = 0; Done = 0; Seconds = 0; Guess = $false; State = 'waiting' }
    @{ Name = '3  Storing the loading pipelines'; Total = 0; Done = 0; Seconds = 0; Guess = $false; State = 'waiting' }
)
$madeBefore = 0; $known = -1; $noBook = $false
function Read-Line([string]$l) {
    if ($l -match '^(\d+) shaders in the cache, (\d+) do not translate, (\d+) s') {
        $s = $stages[0]; $s.Done = [int]$Matches[1]; $s.Total = $s.Done; $s.Guess = $false; $s.Seconds = [int]$Matches[3]; $s.State = 'done'
        try { New-Item -ItemType Directory -Force $cacheDir | Out-Null; Set-Content $memo ([int]$Matches[1] + [int]$Matches[2]) } catch { }
    } elseif ($l -match '^(\d+) shaders in the cache, (\d+) s$') {
        $s = $stages[0]; $s.Done = [int]$Matches[1]; $s.Seconds = [int]$Matches[2]; $s.State = 'running'
        if ($s.Done -gt $s.Total) { $s.Total = $s.Done }
    } elseif ($l -match '^(\d+) pipelines known, (\d+) made before .*?; (\d+) to make') {
        $script:known = [int]$Matches[1]; $script:madeBefore = [int]$Matches[2]
        $s = $stages[1]; $s.Total = [int]$Matches[3]; $s.State = 'running'; $stages[0].State = 'done'
        if ($script:known -eq 0) { $script:noBook = $true; $s.State = 'done' }
        elseif ($s.Total -eq 0) { $s.State = 'done' }
    } elseif ($l -match '^(\d+) of (\d+), (\d+) s$') {
        $s = $stages[1]; $s.Done = [int]$Matches[1]; $s.Total = [int]$Matches[2]; $s.Seconds = [int]$Matches[3]; $s.State = 'running'
    } elseif ($l -match '^(\d+) made in (\d+) s') {
        $s = $stages[1]; $s.Done = $s.Total; $s.Seconds = [int]$Matches[2]; $s.State = 'done'
    } elseif ($l -match '^into the pipeline library: (\d+) pipelines') {
        $s = $stages[2]; $s.Total = [int]$Matches[1]; $s.State = 'running'; $stages[1].State = 'done'
    } elseif ($l -match '^(\d+) of (\d+) in the library, (\d+) s') {
        $s = $stages[2]; $s.Done = [int]$Matches[1]; $s.Total = [int]$Matches[2]; $s.Seconds = [int]$Matches[3]; $s.State = 'running'
    } elseif ($l -match '^(\d+) of (\d+) in the pipeline library in (\d+) s') {
        $s = $stages[2]; $s.Done = [int]$Matches[1]; $s.Total = [int]$Matches[2]; $s.Seconds = [int]$Matches[3]; $s.State = 'done'
    }
}
function Format-Time([double]$s) {
    if ($s -lt 60) { return '{0:N0} s' -f $s }
    $m = [math]::Floor($s / 60); return '{0} min {1:00} s' -f $m, [math]::Floor($s - 60 * $m)
}

# ---- The window ----------------------------------------------------------------------------------------------
$bg = [System.Drawing.Color]::FromArgb(24, 24, 28); $panel = [System.Drawing.Color]::FromArgb(38, 38, 46)
$accent = [System.Drawing.Color]::FromArgb(232, 90, 120); $text = [System.Drawing.Color]::FromArgb(235, 235, 240)
$dim = [System.Drawing.Color]::FromArgb(160, 160, 172); $good = [System.Drawing.Color]::FromArgb(110, 200, 140)
$form = New-Object System.Windows.Forms.Form
$form.Text = 'longroad - warming up'; $form.ClientSize = New-Object System.Drawing.Size(620, 560)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false
$form.BackColor = $bg; $form.ForeColor = $text; $form.Font = New-Object System.Drawing.Font('Segoe UI', 10)
$title = New-Object System.Windows.Forms.Label
$title.Text = 'Warming up'; $title.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 15)
$title.Location = New-Object System.Drawing.Point(20, 12); $title.AutoSize = $true; $form.Controls.Add($title)
$intro = New-Object System.Windows.Forms.Label
$intro.Text = "Everything the game will need is prepared now, so it does not stop to make it while you play. " +
    "What is done is kept: stopping is safe, the next warm-up goes on from there. A new build or graphics driver needs a new one."
$intro.ForeColor = $dim; $intro.Location = New-Object System.Drawing.Point(22, 48); $intro.Size = New-Object System.Drawing.Size(580, 64)
$form.Controls.Add($intro)
$rows = @()
$y = 120
foreach ($s in $stages) {
    $name = New-Object System.Windows.Forms.Label; $name.Text = $s.Name; $name.Location = New-Object System.Drawing.Point(20, $y)
    $name.Size = New-Object System.Drawing.Size(330, 22); $form.Controls.Add($name)
    $info = New-Object System.Windows.Forms.Label; $info.ForeColor = $dim; $info.TextAlign = 'TopRight'
    $info.Location = New-Object System.Drawing.Point(350, $y); $info.Size = New-Object System.Drawing.Size(250, 22); $form.Controls.Add($info)
    $bar = New-Object System.Windows.Forms.ProgressBar; $bar.Location = New-Object System.Drawing.Point(22, ($y + 24))
    $bar.Size = New-Object System.Drawing.Size(578, 14); $bar.Maximum = 1000; $form.Controls.Add($bar)
    $rows += @{ Name = $name; Info = $info; Bar = $bar }
    $y += 54
}
$overall = New-Object System.Windows.Forms.Label; $overall.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 10.5)
$overall.Location = New-Object System.Drawing.Point(20, ($y + 2)); $overall.Size = New-Object System.Drawing.Size(580, 44); $form.Controls.Add($overall)
$box = New-Object System.Windows.Forms.TextBox; $box.Multiline = $true; $box.ReadOnly = $true; $box.ScrollBars = 'Vertical'
$box.BackColor = $panel; $box.ForeColor = $dim; $box.BorderStyle = 'None'; $box.Font = New-Object System.Drawing.Font('Consolas', 8.5)
$box.Location = New-Object System.Drawing.Point(22, ($y + 50)); $box.Size = New-Object System.Drawing.Size(578, 150); $form.Controls.Add($box)
$startAfter = New-Object System.Windows.Forms.CheckBox; $startAfter.Text = 'Start the game when it is done'; $startAfter.Checked = $true
$startAfter.ForeColor = $dim; $startAfter.AutoSize = $true; $startAfter.Location = New-Object System.Drawing.Point(22, ($y + 212)); $form.Controls.Add($startAfter)
function New-Button([string]$label, [int]$x, $color) {
    $b = New-Object System.Windows.Forms.Button; $b.Text = $label; $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderColor = $color
    $b.ForeColor = $color; $b.BackColor = $bg; $b.Size = New-Object System.Drawing.Size(140, 32); $b.Cursor = 'Hand'
    $b.Location = New-Object System.Drawing.Point($x, ($y + 206)); $form.Controls.Add($b); $b
}
$stop = New-Button 'Stop' 300 $accent
$play = New-Button 'Start the game' 460 $good; $play.Enabled = $false
$form.ClientSize = New-Object System.Drawing.Size(620, ($y + 252))

# ---- Running it ----------------------------------------------------------------------------------------------
$run = New-Object LongroadPreloadRun
$began = Get-Date
$script:result = 2
$script:finished = $false
if ($Replay) { $run.Replay($Replay, $ReplayMs) }
else {
    if (-not $Exe -or -not (Test-Path -LiteralPath $Exe)) { [System.Windows.Forms.MessageBox]::Show("longroad.exe not found: $Exe", 'Warm-up') | Out-Null; exit 2 }
    $run.Start($Exe, $GameDir)
}
$logWriter = $null
if ($Log) { try { $logWriter = [IO.StreamWriter]::new($Log, $true, [Text.UTF8Encoding]::new($false)); $logWriter.AutoFlush = $true } catch { } }
$tail = New-Object System.Collections.Generic.List[string]

$stop.Add_Click({
    if ($script:finished) { $script:result = 2; $form.Close(); return }
    $a = [System.Windows.Forms.MessageBox]::Show('Stop the warm-up? What is done so far is kept; the next warm-up goes on from there.', 'Stop', 'YesNo', 'Question')
    if ($a -eq 'Yes') { $run.Stop(); $script:result = 2; $form.Close() }
})
$play.Add_Click({ $script:result = 0; $form.Close() })
$form.Add_FormClosing({
    param($sender, $e)
    if (-not $script:finished -and $script:result -ne 2) { $run.Stop() }
    elseif (-not $script:finished) { $run.Stop() }
})

$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 250
$timer.Add_Tick({
    $line = $null; $changed = $false
    while ($run.Lines.TryDequeue([ref]$line)) {
        Read-Line $line; $changed = $true
        if ($logWriter) { $logWriter.WriteLine($line) }
        # The box keeps what the warm-up says to people; the engine's own timestamped lines go to the log file only.
        if ($line -notmatch '^\d+ (of \d+|shaders in the cache),' -and $line -notmatch '^(\x1b\[[0-9;]*m)*\d{4}-\d\d-\d\dT') { $tail.Add($line); if ($tail.Count -gt 300) { $tail.RemoveAt(0) } }
    }
    if ($changed) { $box.Lines = $tail.ToArray(); $box.SelectionStart = $box.TextLength; $box.ScrollToCaret() }
    $elapsed = ((Get-Date) - $began).TotalSeconds
    $left = 0.0; $leftKnown = $true
    for ($i = 0; $i -lt 3; $i++) {
        $s = $stages[$i]; $r = $rows[$i]
        $frac = if ($s.Total -gt 0) { [math]::Min(1.0, $s.Done / $s.Total) } elseif ($s.State -eq 'done') { 1.0 } else { 0.0 }
        $r.Bar.Value = [int](1000 * $frac)
        $count = if ($s.Total -gt 0) { '{0:N0} of {1}{2:N0}' -f $s.Done, $(if ($s.Guess) { 'about ' } else { '' }), $s.Total } else { '' }
        switch ($s.State) {
            'done' { $r.Info.Text = $(if ($s.Total -gt 0) { "$count, $(Format-Time $s.Seconds)" } else { 'nothing to do' }); $r.Info.ForeColor = $good }
            'running' {
                $rate = if ($s.Seconds -gt 3 -and $s.Done -gt 0) { $s.Done / $s.Seconds } else { 0 }
                if ($rate -gt 0 -and $s.Total -gt $s.Done) { $left += ($s.Total - $s.Done) / $rate } elseif ($s.Total -gt $s.Done) { $leftKnown = $false }
                $r.Info.Text = "$count, $(Format-Time $s.Seconds)"; $r.Info.ForeColor = $text
            }
            default { $r.Info.Text = 'waiting'; $r.Info.ForeColor = $dim; if ($i -eq 1 -and $stages[0].State -ne 'done') { $leftKnown = $false } }
        }
    }
    if ($run.Ended -and -not $script:finished) {
        $script:finished = $true
        $ok = $run.ExitCode -eq 0
        if ($ok) { foreach ($s in $stages) { if ($s.State -ne 'done') { $s.State = 'done' } } }
        $stop.Text = 'Close'; $play.Enabled = $true
        if ($ok -and $startAfter.Checked) { $script:result = 0; $form.Close(); return }
    }
    if ($script:finished) {
        if ($run.ExitCode -eq 0) {
            $overall.ForeColor = $good
            $overall.Text = "Done in $(Format-Time $elapsed)." + $(if ($script:noBook) { ' No pipelines were known yet: play once, then warm up again for the full warm-up.' } else { ' The game will start warm.' })
        } else { $overall.ForeColor = $accent; $overall.Text = "The warm-up stopped with an error (code $($run.ExitCode)): see the lines below." }
    } else {
        $overall.ForeColor = $text
        $soFar = "Running for $(Format-Time $elapsed)"
        $more = if ($stages[1].State -eq 'running' -and $script:madeBefore -gt 0) { " ($($script:madeBefore.ToString('N0')) made in an earlier warm-up)" } else { '' }
        $overall.Text = $soFar + $(if ($leftKnown -and $left -gt 0) { ", about $(Format-Time $left) left" } elseif ($stages[0].State -eq 'running') { ', time left known once stage 2 starts' } else { '' }) + $more
    }
})
$timer.Start()
# launch.ps1 starts this PowerShell hidden (no console window flashing up), and Windows then gives the first window
# the process shows that same "hidden": the warm-up window ran unseen (2026-12-02, started from the launcher). Once it
# is up it is shown again and brought to the front, which Windows takes as asked.
if (-not ('LongroadShowWindow' -as [type])) {
    Add-Type -Name LongroadShowWindow -Namespace '' -MemberDefinition '[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int c); [DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr h);'
}
$form.Add_Shown({
    if (-not [LongroadShowWindow]::IsWindowVisible($form.Handle)) { [void][LongroadShowWindow]::ShowWindow($form.Handle, 1) }
    [void][LongroadShowWindow]::SetForegroundWindow($form.Handle)
})
[void]$form.ShowDialog()
$timer.Stop()
if ($logWriter) { $logWriter.Dispose() }
exit $script:result
