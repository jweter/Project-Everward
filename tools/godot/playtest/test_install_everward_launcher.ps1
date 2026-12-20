# Isolated install preflight and refusal checks; no fake engine executed.
$ErrorActionPreference='Stop'
$installer=Join-Path $PSScriptRoot 'install_everward_launcher.ps1'
$root=Join-Path ([IO.Path]::GetTempPath()) ('everward-install-test-'+[guid]::NewGuid())
$checks=0
function Assert-Install([int]$expected,[string]$pattern){
    $lines=@(& powershell.exe -NoProfile -File $installer -Root $root)
    if($LASTEXITCODE -ne $expected -or !($lines -match $pattern)){throw "Unexpected installer outcome: $lines"}
    $script:checks++
}
try{
    New-Item -ItemType Directory $root|Out-Null
    $old=Join-Path $root 'play_everward.cmd'
    Set-Content $old 'legacy sentinel'
    $before=(Get-FileHash $old).Hash
    Assert-Install 2 'No activated verified build'
    $repo=Join-Path $root 'candidate\repo'
    $source=Join-Path $repo 'tools\godot\playtest'
    $proj=Join-Path $repo 'tools\godot\world-spike'
    $bin=Join-Path $repo 'tools\godot\sim-binding\project\bin'
    New-Item -ItemType Directory -Force $source,(Join-Path $proj 'earned_eye'),$bin,(Join-Path $root 'runtime')|Out-Null
    $pointer=Join-Path $root 'active-repo.txt'
    Set-Content $pointer $repo
    $pointerBefore=(Get-FileHash $pointer).Hash
    Assert-Install 2 'Missing verification manifest'
    Copy-Item (Join-Path $PSScriptRoot 'launch_everward.ps1'),(Join-Path $PSScriptRoot 'play_everward.cmd') $source
    $engine=Join-Path $root 'runtime\godot.windows.editor.x86_64.exe'
    Set-Content $engine 'fixture, never execute'
    $dll=Join-Path $bin 'everward_sim.windows.template_debug.x86_64.dll'
    Set-Content $dll 'fixture'
    Set-Content (Join-Path $proj 'project.godot') 'config_version=5'
    Set-Content (Join-Path $proj 'earned_eye\awakening.tscn') '[gd_scene format=3]'
    git -C $repo init -q
    git -C $repo add .
    git -C $repo -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
    if($LASTEXITCODE){throw 'Fixture commit failed'}
    $manifest=Join-Path (Split-Path $repo) 'verified.json'
    @{repo=$repo;godot=$engine;commit=(& git -C $repo rev-parse HEAD).Trim();parity_lines=1;dll_sha256=(Get-FileHash $dll).Hash;fixture_only=$true}|ConvertTo-Json|Set-Content $manifest
    Assert-Install 0 'INSTALL_CHECK_PASS'
    Add-Content (Join-Path $source 'play_everward.cmd') 'rem altered'
    Assert-Install 2 'checkout is modified'
    if((Get-FileHash $old).Hash -ne $before -or (Get-FileHash $pointer).Hash -ne $pointerBefore -or (Test-Path (Join-Path $root 'launch_everward.ps1'))){throw 'Preflight changed installed files'}
    $checks++
    Write-Host "INSTALL_PREFLIGHT_PASS checks=$checks"
}finally{
    if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}
}
# Expected refusal cases intentionally return nonzero; the assertions above own test truth.
exit 0
