# Windows-only regression for the launcher, using a disposable synthetic build.
$ErrorActionPreference='Stop'
$launcher=Join-Path $PSScriptRoot 'launch_everward.ps1'
$root=Join-Path ([IO.Path]::GetTempPath()) ('everward-launch-test-'+[guid]::NewGuid())
$checks=0
function Assert-Launch([string]$label,[int]$expected,[string]$pattern){
    $lines=@(& powershell.exe -NoProfile -File $launcher -Root $root -Check)
    $rc=$LASTEXITCODE
    if($rc -ne $expected -or !($lines -match $pattern)){throw "$label failed: $rc $lines"}
    $script:checks++
}
try{
    New-Item -ItemType Directory -Path $root|Out-Null
    Assert-Launch 'missing pointer' 2 'No verified Genesis build'
    $repo=Join-Path $root 'candidate\repo'
    $project=Join-Path $repo 'tools\godot\world-spike'
    $bin=Join-Path $repo 'tools\godot\sim-binding\project\bin'
    New-Item -ItemType Directory -Force $project,$bin,(Join-Path $root 'runtime')|Out-Null
    $engine=Join-Path $root 'runtime\godot.windows.editor.x86_64.exe'
    Set-Content $engine 'synthetic fixture; never execute'
    $dll=Join-Path $bin 'everward_sim.windows.template_debug.x86_64.dll'
    Set-Content $dll 'fixture dll'
    Set-Content (Join-Path $root 'active-repo.txt') $repo
    Assert-Launch 'missing manifest' 2 'Missing verified build manifest'
    & git -C $repo init -q
    if($LASTEXITCODE){throw 'git init failed'}
    Set-Content (Join-Path $repo '.gitignore') 'tools/godot/sim-binding/project/bin/'
    Set-Content (Join-Path $project 'project.godot') 'config_version=5'
    & git -C $repo add .
    & git -C $repo -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm 'fixture'
    if($LASTEXITCODE){throw 'fixture commit failed'}
    $sha=(& git -C $repo rev-parse HEAD).Trim()
    $m=@{repo=$repo;godot=$engine;commit=$sha;parity_lines=1;dll_sha256=(Get-FileHash $dll).Hash}
    $manifest=Join-Path (Split-Path $repo) 'verified.json'
    $m|ConvertTo-Json|Set-Content $manifest
    Assert-Launch 'old build' 2 'no Genesis awakening scene'
    New-Item -ItemType Directory (Join-Path $project 'earned_eye')|Out-Null
    Set-Content (Join-Path $project 'earned_eye\awakening.tscn') '[gd_scene format=3]'
    Assert-Launch 'dirty source' 2 'checkout is modified'
    & git -C $repo add .
    & git -C $repo -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm 'awakening fixture'
    Assert-Launch 'wrong revision' 2 'revision mismatch'
    $m.commit=(& git -C $repo rev-parse HEAD).Trim()
    $m|ConvertTo-Json|Set-Content $manifest
    Assert-Launch 'valid target' 0 'GENESIS LAUNCH TARGET: .*res://earned_eye/awakening.tscn'
    $pointer=Join-Path $root 'active-repo.txt'
    Remove-Item -LiteralPath $pointer
    $lines=@(& powershell.exe -NoProfile -File $launcher -Root $root -CandidateRepo $repo -Check)
    if($LASTEXITCODE -ne 0 -or !($lines -match 'CANDIDATE INSPECTION ONLY') -or (Test-Path $pointer)){throw 'Candidate check incorrectly depends on or changes active pointer'}
    $checks++
    foreach($extra in @(@(),@('-Legacy','-Check'),@('-Check','-Smoke'))){
        $lines=@(& powershell.exe -NoProfile -File $launcher -Root $root -CandidateRepo $repo @extra)
        if($LASTEXITCODE -ne 2 -or !($lines -match 'Candidate inspection requires')){throw "Unsafe candidate mode: $extra"}
        $checks++
    }
    Set-Content $pointer $repo
    $before=(Get-FileHash $pointer).Hash
    $lines=@(& powershell.exe -NoProfile -File $launcher -Root $root -CandidateRepo $repo -Check)
    if($LASTEXITCODE -ne 0 -or (Get-FileHash $pointer).Hash -ne $before){throw 'Candidate check modified active pointer'}
    $checks++
    Set-Content $dll 'tampered fixture'
    Assert-Launch 'DLL drift' 2 'extension hash mismatch'
    Write-Host "LAUNCH_CONTRACT_PASS checks=$checks"
}finally{
    # Only this uniquely created synthetic directory.
    if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}
}
# Expected refusal cases intentionally return nonzero; the assertions above own test truth.
exit 0
