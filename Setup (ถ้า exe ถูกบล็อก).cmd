@echo off
rem Same installer as the exe, for when antivirus blocks the exe.
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0files\setup.ps1"
