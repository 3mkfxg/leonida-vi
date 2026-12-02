@echo off
rem Starts the game with longroad: looks at this PC (NVIDIA, AMD or Intel), picks the settings, starts.
rem Switches pass through, e.g.  Play-Longroad.cmd -Check   or   Play-Longroad.cmd -Preload   (scripts\play-longroad.ps1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\play-longroad.ps1" %*
if errorlevel 1 pause
