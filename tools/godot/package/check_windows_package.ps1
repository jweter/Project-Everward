# Starts an unpacked copy of Everward and checks that the real opening scene loads with its simulation.
param([Parameter(Mandatory)][string]$Folder)
$ErrorActionPreference = 'Stop'
$game = Join-Path $Folder 'Everward.exe'
foreach ($name in 'Everward.exe', 'Everward.pck', 'START HERE.txt', 'Everward (low graphics).cmd', 'Licences.txt') {
    if (!(Test-Path -LiteralPath (Join-Path $Folder $name) -PathType Leaf)) { throw "Missing $name" }
}

# Nothing outside Windows itself may be needed: a laptop with only office software has no compiler runtime.
$dll = @(Get-ChildItem -LiteralPath $Folder -Filter 'everward_sim*.dll')
if ($dll.Count -ne 1) { throw "Expected one simulation library, found $($dll.Count)" }
$text = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($dll[0].FullName))
if ($text -match '(?i)(vcruntime|msvcp|libstdc|libgcc|libwinpthread)[\w-]*\.dll') { throw "The library needs $($Matches[0])" }

$log = Join-Path ([IO.Path]::GetTempPath()) ('everward-' + [guid]::NewGuid() + '.log')
$run = Start-Process -FilePath $game -WorkingDirectory $env:SystemRoot -PassThru -ArgumentList @(
    '--headless', '--log-file', "`"$log`"", '--', '--verify-opening-startup')
$handle = $run.Handle
if (!$run.WaitForExit(120000)) { Stop-Process -Id $run.Id; Get-Content $log; throw 'The game did not finish its opening check in two minutes' }
$lines = @(Get-Content -LiteralPath $log)
$lines | Out-Host
if ($run.ExitCode -ne 0 -or !($lines -match '^OPENING_STARTUP_PASS') -or ($lines -match 'SCRIPT ERROR|ERROR:')) {
    throw "The opening scene did not start (exit $($run.ExitCode))"
}
Write-Host 'WINDOWS_PACKAGE_PASS'
