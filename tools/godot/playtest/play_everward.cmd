@echo off
title Everward (Godot)
setlocal
set "MODE="
if "%~1"=="" set "MODE=-Update"
if /i "%~1"=="--offline" set "MODE=-Offline"
if /i "%~1"=="--update-only" set "MODE=-Update -Check"
if /i "%~1"=="--check" set "MODE=-Check"
if /i "%~1"=="--smoke" set "MODE=-Smoke"
if /i "%~1"=="--legacy" set "MODE=-Legacy"
if /i "%~1"=="--legacy" if /i "%~2"=="--check" set "MODE=-Legacy -Check"
if not "%~1"=="" if not defined MODE (
  echo Unknown option. Use --offline, --update-only, --check, --smoke, or --legacy.
  exit /b 2
)
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0launch_everward.ps1" %MODE%
set "RC=%ERRORLEVEL%"
if "%~1"=="" if not "%RC%"=="0" pause
if /i "%~1"=="--offline" if not "%RC%"=="0" pause
exit /b %RC%
