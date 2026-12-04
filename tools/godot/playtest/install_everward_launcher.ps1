# Run only after the existing updater has activated an owner-approved build.
param([string]$Root='C:\IronGod\Everward',[switch]$Install)
$ErrorActionPreference='Stop'
$mutex=New-Object System.Threading.Mutex($false,'Local\EverwardManualUpdater')
$locked=$false
try{
    $locked=$mutex.WaitOne(0)
    if(!$locked){throw 'Updater is running; launcher installation refused.'}
    $pointer=Join-Path $Root 'active-repo.txt'
    if(!(Test-Path -LiteralPath $pointer -PathType Leaf)){throw 'No activated verified build. Complete the existing updater approval first.'}
    $pointerHash=(Get-FileHash -LiteralPath $pointer).Hash
    $repo=(Resolve-Path -LiteralPath (Get-Content -LiteralPath $pointer -TotalCount 1)).Path
    $manifest=Join-Path (Split-Path $repo) 'verified.json'
    if(!(Test-Path -LiteralPath $manifest -PathType Leaf)){throw 'Missing verification manifest.'}
    $m=Get-Content -LiteralPath $manifest -Raw|ConvertFrom-Json
    $sha=(& git -C $repo rev-parse HEAD).Trim()
    if($LASTEXITCODE -ne 0 -or $sha -ne $m.commit){throw 'Active source revision mismatch.'}
    $dirty=@(& git -C $repo status --porcelain)
    if($LASTEXITCODE -ne 0 -or $dirty.Count){throw 'Active source checkout is modified.'}
    $source=Join-Path $repo 'tools\godot\playtest'
    $names=@('launch_everward.ps1','play_everward.cmd')
    foreach($name in $names){
        if(!(Test-Path -LiteralPath (Join-Path $source $name) -PathType Leaf)){throw "Activated build lacks $name"}
        & git -C $repo ls-files --error-unmatch -- "tools/godot/playtest/$name" | Out-Null
        if($LASTEXITCODE){throw "Untracked launcher source: $name"}
    }
    $launcher=Join-Path $source $names[0]
    & powershell.exe -NoProfile -File $launcher -Root $Root -Check
    if($LASTEXITCODE){throw 'Active candidate verification failed.'}
    if(!$Install){Write-Host 'INSTALL_CHECK_PASS: no files changed.';exit 0}
    if(Get-Process 'godot*' -ErrorAction SilentlyContinue){throw 'Close Godot before installing the launcher.'}
    & powershell.exe -NoProfile -File $launcher -Root $Root -Smoke
    if($LASTEXITCODE){throw 'Actual awakening startup failed; no launcher installed.'}
    if((Get-FileHash -LiteralPath $pointer).Hash -ne $pointerHash){throw 'Active pointer changed; installation refused.'}
    $backup=Join-Path $Root ('launcher-backup-'+[guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $backup|Out-Null
    $replaced=@()
    try{
        foreach($name in $names){
            $target=Join-Path $Root $name
            $staged=Join-Path $backup ($name+'.new')
            Copy-Item -LiteralPath (Join-Path $source $name) -Destination $staged
            if(Test-Path -LiteralPath $target){
                [IO.File]::Replace($staged,$target,(Join-Path $backup $name))
            }else{
                [IO.File]::Move($staged,$target)
            }
            $replaced+= $name
        }
        & (Join-Path $Root 'play_everward.cmd') --check
        if($LASTEXITCODE){throw 'Installed desktop wrapper check failed.'}
        if((Get-FileHash -LiteralPath $pointer).Hash -ne $pointerHash){throw 'Active pointer changed.'}
        Write-Host "INSTALL_PASS: existing shortcut target now uses Genesis. Backup: $backup"
    }catch{
        [array]::Reverse($replaced)
        foreach($name in $replaced){
            $target=Join-Path $Root $name
            $previous=Join-Path $backup $name
            if(Test-Path -LiteralPath $previous){
                Copy-Item -LiteralPath $previous -Destination $target -Force
            }else{
                Remove-Item -LiteralPath $target
            }
        }
        throw
    }
    exit 0
}catch{
    Write-Host "Launcher install refused or rolled back: $_"
    exit 2
}finally{
    if($locked){$mutex.ReleaseMutex()}
    $mutex.Dispose()
}
