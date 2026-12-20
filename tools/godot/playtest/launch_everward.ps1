# Installed beside the existing updater; delegates all build/promotion decisions to it.
param([switch]$Check,[switch]$Smoke,[switch]$Legacy,[switch]$Update,[switch]$Offline,[string]$Root=$PSScriptRoot,[string]$CandidateRepo)
$ErrorActionPreference='Stop'
# Query the canonical public main ref without modifying any local checkout.
function Get-LatestMainRevision {
    $priorPrompt=$env:GIT_TERMINAL_PROMPT
    $ErrorActionPreference='Continue' # native git exit status is checked explicitly
    $env:GIT_TERMINAL_PROMPT='0'
    try {
        $lines=@(& git -c http.lowSpeedLimit=1 -c http.lowSpeedTime=20 ls-remote --exit-code 'https://github.com/jweter/Project-Everward.git' refs/heads/main 2>$null)
        $rc=$LASTEXITCODE
        if($rc -ne 0 -or $lines.Count -ne 1 -or $lines[0] -notmatch '^[0-9a-f]{40}\s+refs/heads/main$'){
            throw 'Cannot verify latest main revision. No stale build launched. Use --offline explicitly to play the last verified build.'
        }
        return ($lines[0] -split '\s+')[0]
    } finally {
        $env:GIT_TERMINAL_PROMPT=$priorPrompt
    }
}

function Get-ActivatedRevision {
    $ErrorActionPreference='Continue' # an invalid git pointer is not a current revision
    $pointer=Join-Path $Root 'active-repo.txt'
    if(!(Test-Path -LiteralPath $pointer -PathType Leaf)){return ''}
    $repo=Get-Content -LiteralPath $pointer -TotalCount 1
    if([string]::IsNullOrWhiteSpace($repo) -or !(Test-Path -LiteralPath $repo -PathType Container)){return ''}
    $lines=@(& git -C $repo rev-parse HEAD 2>$null)
    if($LASTEXITCODE -ne 0 -or $lines.Count -ne 1 -or $lines[0] -notmatch '^[0-9a-f]{40}$'){return ''}
    return $lines[0]
}

function Invoke-UpdateIfNeeded {
    Write-Host 'Checking Everward main for updates...'
    $wanted=Get-LatestMainRevision
    $active=Get-ActivatedRevision
    if($active -eq $wanted){
        Write-Host "Already current: $wanted. Verifying activated build."
        return $wanted
    }
    $updater=Join-Path $Root 'update_everward.ps1'
    if(!(Test-Path -LiteralPath $updater -PathType Leaf)){throw "Existing updater missing: $updater. No alternate installer or unverified checkout used."}
    if(Get-Process 'godot*' -ErrorAction SilentlyContinue){throw 'Close Godot before updating Everward.'}
    Write-Host "Update available: $wanted. Running existing verified-build updater; approve promotion when prompted."
    Push-Location -LiteralPath $Root
    try {
        # Child process: preserve its interactive prompt, mutex, admission, build and verification gates.
        # Do not pipe input, pass bypass flags, alter the pointer, or invoke a second updater.
        $child=Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile','-File',('"' + $updater + '"')) -NoNewWindow -Wait -PassThru
        $rc=$child.ExitCode
    } finally {
        Pop-Location
    }
    if($rc -ne 0){throw "Everward Update returned exit $rc. No stale build launched."}
    # Main can advance during build. Require the actually activated revision to match the
    # currently published main; cancellation or a failed promotion cannot look successful.
    $latest=Get-LatestMainRevision
    if((Get-ActivatedRevision) -ne $latest){throw 'Latest main was not activated (promotion declined, verification failed, or main advanced). Run Everward again when ready. No stale build launched.'}
    Write-Host "Update activated: $latest. Verifying activated build."
    return $latest
}

try {
    if($CandidateRepo -and ($Legacy -or $Update -or $Offline -or (!$Check -and !$Smoke) -or ($Check -and $Smoke))){
        throw 'Candidate inspection requires exactly one of -Check or -Smoke and cannot launch a graphical or legacy session.'
    }
    if($Update -and ($Legacy -or $Smoke -or $Offline)){throw 'Update cannot be combined with legacy, offline or smoke diagnostics.'}
    if($Legacy){
        $engine='C:\IronGod\TestTemp\godot-spike\godot-voxel\godot.windows.editor.x86_64.exe'
        $project='C:\IronGod\TestTemp\slice-ev11\repo\tools\godot\world-spike'
        if($Smoke){throw 'Legacy diagnostics do not satisfy Genesis startup smoke.'}
        if(!(Test-Path -LiteralPath $engine -PathType Leaf) -or !(Test-Path -LiteralPath (Join-Path $project 'project.godot') -PathType Leaf)){throw 'Legacy diagnostic unavailable.'}
        Write-Host 'LEGACY DIAGNOSTIC ONLY: not Genesis.'
        if(!$Check){ & $engine --path $project -- --sim; exit $LASTEXITCODE }
        exit 0
    }
    $expectedRevision=''
    if($Update){$expectedRevision=Invoke-UpdateIfNeeded}
    if($CandidateRepo){
        $repo=$CandidateRepo
    }else{
        $pointer=Join-Path $Root 'active-repo.txt'
        if(!(Test-Path -LiteralPath $pointer -PathType Leaf)){throw 'No verified Genesis build is active. Use Everward Update and approve promotion after verification. For the old flight diagnostic use -Legacy explicitly.'}
        $repo=Get-Content -LiteralPath $pointer -TotalCount 1
    }
    if([string]::IsNullOrWhiteSpace($repo)){throw 'Empty active build pointer.'}
    $repo=(Resolve-Path -LiteralPath $repo).Path
    $manifest=Join-Path (Split-Path -Parent $repo) 'verified.json'
    if(!(Test-Path -LiteralPath $manifest -PathType Leaf)){throw 'Missing verified build manifest.'}
    $m=Get-Content -LiteralPath $manifest -Raw|ConvertFrom-Json
    if($m.commit -notmatch '^[0-9a-f]{40}$' -or $m.parity_lines -lt 1 -or $m.dll_sha256 -notmatch '^[0-9a-fA-F]{64}$'){throw 'Incomplete verification manifest.'}
    if((Resolve-Path -LiteralPath $m.repo).Path -ne $repo){throw 'Manifest repository mismatch.'}
    $engine=Join-Path $Root 'runtime\godot.windows.editor.x86_64.exe'
    if((Resolve-Path -LiteralPath $m.godot).Path -ne (Resolve-Path -LiteralPath $engine).Path){throw 'Manifest engine mismatch.'}
    $sha=(& git -C $repo rev-parse HEAD).Trim()
    if($LASTEXITCODE -ne 0 -or $sha -ne $m.commit){throw 'Active source revision mismatch.'}
    if($Update -and $sha -ne $expectedRevision){throw 'Activated revision changed after the update check. Launch refused.'}
    $dirty=@(& git -C $repo status --porcelain)
    if($LASTEXITCODE -ne 0 -or $dirty.Count){throw 'Active source checkout is modified.'}
    $dll=Join-Path $repo 'tools\godot\sim-binding\project\bin\everward_sim.windows.template_debug.x86_64.dll'
    if((Get-FileHash -LiteralPath $dll).Hash -ne $m.dll_sha256){throw 'Active native extension hash mismatch.'}
    $project=Join-Path $repo 'tools\godot\world-spike'
    $scene='res://earned_eye/awakening.tscn'
    if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot') -PathType Leaf) -or !(Test-Path -LiteralPath (Join-Path $project 'earned_eye\awakening.tscn') -PathType Leaf)){throw 'Verified build has no Genesis awakening scene.'}
    if($CandidateRepo){Write-Host 'CANDIDATE INSPECTION ONLY: no promotion or graphical launch.'}
    if(!$Update -and !$Check -and !$Smoke){Write-Host 'OFFLINE PLAY: using the last verified activated build without checking main.'}
    Write-Host "GENESIS LAUNCH TARGET: $sha $scene"
    if($Smoke){
        $temp=Join-Path ([IO.Path]::GetTempPath()) ('everward-startup-'+[guid]::NewGuid())
        New-Item -ItemType Directory $temp|Out-Null
        try{
            $stdout=Join-Path $temp 'stdout.log'
            $stderr=Join-Path $temp 'stderr.log'
            $proc=Start-Process -FilePath $engine -ArgumentList @('--headless','--path',('"' + $project + '"'),$scene,'--','--verify-opening-startup') -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
            $handle=$proc.Handle
            if(!$proc.WaitForExit(30000)){Stop-Process -Id $proc.Id;throw 'Opening startup smoke timed out.'}
            $proc.WaitForExit()
            $rc=$proc.ExitCode
            $lines=@(Get-Content $stdout)
            $errors=@(Get-Content $stderr)
            $lines|Out-Host
            $errors|Out-Host
            if($rc -ne 0 -or !($lines -match '^OPENING_STARTUP_PASS scene=res://earned_eye/awakening.tscn$') -or (($lines+$errors) -match 'SCRIPT ERROR|ERROR:')){throw 'Real opening startup smoke failed.'}
        }finally{
            Remove-Item -LiteralPath $temp -Recurse -Force
        }
    }elseif(!$Check){
        & $engine --path $project $scene
        exit $LASTEXITCODE
    }
    exit 0
}catch{
    Write-Host "Everward launch refused: $_"
    exit 2
}
