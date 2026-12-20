# Windows-only, isolated local Git remote and synthetic updater. No actual game,
# real updater, network, production pointer, or desktop icon is touched.
$ErrorActionPreference='Stop'
$launcher=Join-Path $PSScriptRoot 'launch_everward.ps1'
$root=Join-Path ([IO.Path]::GetTempPath()) ('everward update test '+[guid]::NewGuid())
$checks=0
$priorConfig=@{}
foreach($name in @('GIT_CONFIG_COUNT','GIT_CONFIG_KEY_0','GIT_CONFIG_VALUE_0')){
    $priorConfig[$name]=[Environment]::GetEnvironmentVariable($name,'Process')
}
function Git-Run {
    & git @args | Out-Host
    if($LASTEXITCODE){throw "Fixture git failed: $args"}
}
function Assert-Update([int]$expected,[string]$pattern){
    $lines=@(& powershell.exe -NoProfile -File $launcher -Root $root -Update -Check)
    $rc=$LASTEXITCODE
    if($rc -ne $expected -or !($lines -match $pattern)){throw "Unexpected update outcome: $rc $lines"}
    $script:checks++
}
function Write-Manifest([string]$repo){
    $bin=Join-Path $repo 'tools\godot\sim-binding\project\bin'
    New-Item -ItemType Directory -Force $bin|Out-Null
    $dll=Join-Path $bin 'everward_sim.windows.template_debug.x86_64.dll'
    Set-Content $dll 'synthetic native fixture'
    @{repo=$repo;godot=$engine;commit=(& git -C $repo rev-parse HEAD).Trim();parity_lines=1;dll_sha256=(Get-FileHash $dll).Hash}|ConvertTo-Json|Set-Content (Join-Path (Split-Path $repo) 'verified.json')
}
try{
    $old=Join-Path $root 'old\repo'
    $new=Join-Path $root 'new\repo'
    $remote=Join-Path $root 'remote.git'
    $project=Join-Path $old 'tools\godot\world-spike'
    New-Item -ItemType Directory -Force (Join-Path $project 'earned_eye'),(Join-Path $root 'runtime'),(Split-Path $new)|Out-Null
    $engine=Join-Path $root 'runtime\godot.windows.editor.x86_64.exe'
    Set-Content $engine 'synthetic fixture; must never execute'
    Set-Content (Join-Path $project 'project.godot') 'config_version=5'
    Set-Content (Join-Path $project 'earned_eye\awakening.tscn') '[gd_scene format=3]'
    Set-Content (Join-Path $old '.gitignore') 'tools/godot/sim-binding/project/bin/'
    Git-Run -C $old init -q -b main
    Git-Run -C $old add .
    Git-Run -C $old -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
    Git-Run clone -q --bare $old $remote
    Write-Manifest $old
    $pointer=Join-Path $root 'active-repo.txt'
    Set-Content $pointer $old
    # Process-scoped Git URL rewrite routes the exact production URL to local fixture.
    $remoteUri=([uri]$remote).AbsoluteUri
    $env:GIT_CONFIG_COUNT='1'
    $env:GIT_CONFIG_KEY_0="url.$remoteUri.insteadOf"
    $env:GIT_CONFIG_VALUE_0='https://github.com/jweter/Project-Everward.git'
    Assert-Update 0 'Already current:'
    $updater=Join-Path $root 'update_everward.ps1'
    Git-Run clone -q $remote $new
    Set-Content (Join-Path $new 'new-version.txt') 'new'
    Git-Run -C $new add .
    Git-Run -C $new -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm next
    Git-Run -C $new push -q origin main
    Write-Manifest $new
    Assert-Update 2 'Existing updater missing'
    Set-Content $updater 'exit 17'
    Assert-Update 2 'Everward Update returned exit 17'
    Set-Content $updater 'exit 0'
    Assert-Update 2 'Latest main was not activated'
    if((Get-Content $pointer -TotalCount 1) -ne $old){throw 'Unsuccessful update changed active pointer'}
    # Fixture updater stands in for explicit successful promotion; launcher never writes pointer itself.
    $promotion='Set-Content -LiteralPath (Join-Path $PSScriptRoot ''active-repo.txt'') ''{0}''; exit 0' -f $new.Replace("'","''")
    Set-Content $updater $promotion
    Assert-Update 0 'Update activated:'
    if((Get-Content $pointer -TotalCount 1) -ne $new){throw 'Approved activation was not used'}
    Assert-Update 0 'Already current:'
    Set-Content (Join-Path $new 'tools\godot\sim-binding\project\bin\everward_sim.windows.template_debug.x86_64.dll') 'tampered'
    Assert-Update 2 'extension hash mismatch'
    $env:GIT_CONFIG_KEY_0="url.$(([uri](Join-Path $root 'missing.git')).AbsoluteUri).insteadOf"
    Assert-Update 2 'Cannot verify latest main revision'
    # Diagnostics must remain non-updating even when the remote is unreachable.
    $lines=@(& powershell.exe -NoProfile -File $launcher -Root $root -CandidateRepo $old -Check -Update)
    if($LASTEXITCODE -ne 2 -or !($lines -match 'Candidate inspection requires')){throw 'Candidate mode allowed an update'}
    $checks++
    Write-Host "UPDATE_LAUNCH_CONTRACT_PASS checks=$checks"
}finally{
    foreach($name in $priorConfig.Keys){[Environment]::SetEnvironmentVariable($name,$priorConfig[$name],'Process')}
    if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}
}
# Expected refusal cases intentionally return nonzero; the assertions above own test truth.
exit 0
