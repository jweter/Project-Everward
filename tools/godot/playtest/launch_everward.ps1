# Installed beside the existing updater; never promotes a build.
param([switch]$Check,[switch]$Smoke,[switch]$Legacy,[string]$Root=$PSScriptRoot,[string]$CandidateRepo)
$ErrorActionPreference='Stop'
try {
    if($CandidateRepo -and ($Legacy -or (!$Check -and !$Smoke) -or ($Check -and $Smoke))){
        throw 'Candidate inspection requires exactly one of -Check or -Smoke and cannot launch a graphical or legacy session.'
    }
    if($Legacy){
        $engine='C:\IronGod\TestTemp\godot-spike\godot-voxel\godot.windows.editor.x86_64.exe'
        $project='C:\IronGod\TestTemp\slice-ev11\repo\tools\godot\world-spike'
        if($Smoke){throw 'Legacy diagnostics do not satisfy Genesis startup smoke.'}
        if(!(Test-Path -LiteralPath $engine -PathType Leaf) -or !(Test-Path -LiteralPath (Join-Path $project 'project.godot') -PathType Leaf)){throw 'Legacy diagnostic unavailable.'}
        Write-Host 'LEGACY DIAGNOSTIC ONLY: not Genesis.'
        if(!$Check){ & $engine --path $project -- --sim; exit $LASTEXITCODE }
        exit 0
    }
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
    $dirty=@(& git -C $repo status --porcelain)
    if($LASTEXITCODE -ne 0 -or $dirty.Count){throw 'Active source checkout is modified.'}
    $dll=Join-Path $repo 'tools\godot\sim-binding\project\bin\everward_sim.windows.template_debug.x86_64.dll'
    if((Get-FileHash -LiteralPath $dll).Hash -ne $m.dll_sha256){throw 'Active native extension hash mismatch.'}
    $project=Join-Path $repo 'tools\godot\world-spike'
    $scene='res://earned_eye/awakening.tscn'
    if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot') -PathType Leaf) -or !(Test-Path -LiteralPath (Join-Path $project 'earned_eye\awakening.tscn') -PathType Leaf)){throw 'Verified build has no Genesis awakening scene.'}
    if($CandidateRepo){Write-Host 'CANDIDATE INSPECTION ONLY: no promotion or graphical launch.'}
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
