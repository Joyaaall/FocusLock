@echo off
rem Optional private configuration; paths/secrets must not be committed.
if exist "%~dp0dev-env.local.cmd" call "%~dp0dev-env.local.cmd"
cd /d "%~dp0.."
if /I "%~1"=="--check" (
  where flutter
  where adb
  exit /b
)
cmd /k
