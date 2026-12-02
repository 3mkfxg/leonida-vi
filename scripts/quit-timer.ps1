# Countdown that ends a play session by itself (timed sessions; started by the launcher's "Quit after").
# Waits for longroad.exe, then shows a small always-on-top countdown in the top-right corner of the main screen
# (click-through, never takes focus, so the game keeps the keyboard and pad), red in the last minute. At zero it asks
# the game's window to close, and ends the process if it is still there 10 s later.
# Usage: quit-timer.ps1 -Minutes <n> [-Process longroad]
param([Parameter(Mandatory)][double]$Minutes, [string]$Process = 'longroad')
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System.Windows.Forms;
public class OverlayForm : Form {
    // Never activated, click-through (layered + transparent), not in Alt+Tab (tool window), topmost.
    protected override bool ShowWithoutActivation { get { return true; } }
    protected override CreateParams CreateParams {
        get {
            CreateParams p = base.CreateParams;
            p.ExStyle |= 0x08000000 | 0x00000080 | 0x00080000 | 0x00000020 | 0x00000008;
            return p;
        }
    }
}
'@

# The game: up to 10 minutes for it to start.
$deadline = (Get-Date).AddMinutes(10)
$game = $null
while (-not $game -and (Get-Date) -lt $deadline) {
    $game = Get-Process $Process -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $game) { Start-Sleep -Milliseconds 500 }
}
if (-not $game) { return }
$end = (Get-Date).AddMinutes($Minutes)

$form = New-Object OverlayForm
$form.FormBorderStyle = 'None'
$form.TopMost = $true
$form.ShowInTaskbar = $false
$form.StartPosition = 'Manual'
$form.BackColor = [System.Drawing.Color]::FromArgb(20, 20, 24)
$form.Opacity = 0.8
$form.Size = New-Object System.Drawing.Size(190, 44)
$screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$form.Location = New-Object System.Drawing.Point(($screen.Right - 210), ($screen.Top + 20))
$label = New-Object System.Windows.Forms.Label
$label.Dock = 'Fill'
$label.TextAlign = 'MiddleCenter'
$label.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
$label.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($label)

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 250
$timer.Add_Tick({
    $game.Refresh()
    if ($game.HasExited) { $form.Close(); return }
    $left = $end - (Get-Date)
    if ($left.TotalSeconds -le 0) {
        $timer.Stop()
        $label.Text = 'Quitting...'
        [void]$game.CloseMainWindow()
        if (-not $game.WaitForExit(10000)) { Stop-Process -Id $game.Id -Force -ErrorAction SilentlyContinue }
        $form.Close()
        return
    }
    $label.Text = 'Quits in {0:00}:{1:00}' -f [math]::Floor($left.TotalMinutes), $left.Seconds
    if ($left.TotalSeconds -le 60) { $label.ForeColor = [System.Drawing.Color]::FromArgb(255, 90, 90) }
    # Stay on top of the game's window, which may raise itself.
    $form.TopMost = $true
})
$timer.Start()
# Started hidden by the launcher, Windows would give this first window that "hidden" too (as the warm-up window got,
# 2026-12-02): shown again once up, without taking the focus (SW_SHOWNOACTIVATE).
if (-not ('LongroadTimerShow' -as [type])) {
    Add-Type -Name LongroadTimerShow -Namespace '' -MemberDefinition '[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int c); [DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);'
}
$form.Add_Shown({ if (-not [LongroadTimerShow]::IsWindowVisible($form.Handle)) { [void][LongroadTimerShow]::ShowWindow($form.Handle, 4) } })
[System.Windows.Forms.Application]::Run($form)
