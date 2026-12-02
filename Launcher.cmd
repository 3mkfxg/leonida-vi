@echo off
rem longroad's launcher: pick a build and the options, then play (scripts\launcher.ps1).
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0scripts\launcher.ps1"
