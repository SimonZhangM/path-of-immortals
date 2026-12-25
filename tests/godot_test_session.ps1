# Windows PowerShell 5.1. Scope the profile to the child, even on timeout.
. (Join-Path $PSScriptRoot 'godot_log_status.ps1')

# Only selectors read by tests are candidates. Never clear the caller's
# environment, the launcher profile, or unrelated variables used by tools.
function Get-GodotTestSelectors {
    $keys = @{}
    foreach ($file in [IO.Directory]::EnumerateFiles($PSScriptRoot, '*.gd')) {
        foreach ($match in [regex]::Matches([IO.File]::ReadAllText($file), 'OS\.(?:get|has)_environment\("([A-Z0-9_]+)"\)')) {
            $key = $match.Groups[1].Value
            if ($null -eq [Environment]::GetEnvironmentVariable($key)) { continue }
            if ($key.EndsWith('_ONLY') -or $key -in @(
                'BAISHA_RELOAD_FIXTURE_DIR','BATTLE_RETURN_CASE','BREAKTHROUGH_LEAVE_ACTION','BREAKTHROUGH_LEAVE_TERMINAL',
                'CAPTURE_SPELL_ID','CAPTURE_SPELL_VFX','COMPLETED_BREAKTHROUGH_SAVE_FIXTURE','GATHERING_SAVE_FIXTURE',
                'MENU_OVERLAY_RENDER','MOTHER_BAG_SAVE05_COPY','POI_CATALOG_FULL','POI_REWARD_TESTS','RENDER_204_SHOT',
                'REPLAY_DETAIL_SELECTION','REPLAY_FILTER_VISUAL','REPLAY_INFO_VISUAL','REPLAY_TOOLTIP_VISUAL',
                'SETTINGS_DISPLAY_TEST','SIDE_QUESTS_606_RENDER','SPELL_SLOT_PREVIEW_ELEMENT','SYSTEM_MENU_MODE',
                'SYSTEM_SETTINGS_RENDER','TOWN_SERVICE_LEGACY_DIAGNOSIS'
            )) {
                $keys[$key] = $true
            }
        }
    }
    return $keys.Keys
}

# The editor loads the global theme before its first asset import. Import
# just its tracked font in an isolated, theme-free project at the same res://
# path. Seed only the missing cache file, never edit project.godot.
function Initialize-GodotThemeFont {
    param($Project, $Artifacts, $GodotPath, $TimeoutSeconds, $ShowLog)
    $font = 'assets/fonts/HarmonyOS_Sans_SC_Regular.ttf'
    $config = [IO.File]::ReadAllText((Join-Path $Project 'project.godot'))
    if ($config -notmatch '(?m)^theme/custom="res://data/ui/global_tooltip_theme\.tres"\s*$') { return }
    $source = Join-Path $Project $font
    $remap = [IO.File]::ReadAllText("$source.import")
    if ($remap -notmatch '(?m)^path="res://(\.godot/imported/HarmonyOS_Sans_SC_Regular\.ttf-[a-f0-9]{32}\.fontdata)"\s*$') {
        throw 'Invalid global theme font import path'
    }
    $cache = $Matches[1]
    $target = Join-Path $Project $cache
    if ([IO.File]::Exists($target)) { return }
    $stage = Join-Path $Project ('.godot\test-font-' + [guid]::NewGuid().ToString('N'))
    $copy = Join-Path $stage $font
    New-Item -ItemType Directory -Path $stage -ErrorAction Stop | Out-Null
    try {
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($copy)) | Out-Null
        [IO.File]::WriteAllText((Join-Path $stage 'project.godot'), "config_version=5")
        [IO.File]::Copy($source, $copy)
        [IO.File]::Copy("$source.import", "$copy.import")
        Invoke-GodotProcess -Project $stage -Artifacts $Artifacts -GodotPath $GodotPath -Name 'theme-font' -ExtraArgs @('--headless','--editor','--import','--quit') -TimeoutSeconds $TimeoutSeconds -ShowLog:$ShowLog
        $ready = Get-Item -LiteralPath (Join-Path $stage $cache) -ErrorAction Stop
        if (!$ready.Length) { throw 'Empty theme font cache' }
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target)) | Out-Null
        [IO.File]::Move($ready.FullName, $target)
    } finally {
        $actual = (Resolve-Path -LiteralPath $stage).ProviderPath
        if ($actual -ne $stage -or (Split-Path $actual -Leaf) -notmatch '^test-font-[0-9a-f]{32}$' -or
            (Get-Item -LiteralPath $actual -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected font staging path' }
        Remove-Item -LiteralPath $actual -Recurse -Force
    }
}

function Invoke-IsolatedGodotCheck {
    param(
        [Parameter(Mandatory)][string]$GodotPath,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string[]]$ExtraArgs,
        [ValidateRange(1,3600)][int]$TimeoutSeconds = 120,
        [switch]$ShowLog,
        [switch]$Special,
        [hashtable]$RunInfo = @{},
        [string[]]$Selectors = @(Get-GodotTestSelectors)
    )

    $project = Split-Path -Parent $PSScriptRoot
    $artifacts = Join-Path $project 'artifacts'
    [IO.Directory]::CreateDirectory($artifacts) | Out-Null
    $ignore = Join-Path $artifacts '.gdignore'
    [IO.File]::Open($ignore, 'OpenOrCreate', 'Write', 'ReadWrite').Dispose()

    # Some scripts still write fixed res://artifacts files. Both launchers
    # must use the same lock key, including headless / rendered variants.
    $scriptIndex = [array]::IndexOf($ExtraArgs, '--script')
    $key = if ($scriptIndex -ge 0) { [IO.Path]::GetFileNameWithoutExtension($ExtraArgs[$scriptIndex + 1]) }
           elseif ($ExtraArgs -contains '--import') { 'import' }
           else { $Name }
    if (!$key -or $key -match '[\\/:*?"<>|]' -or $Name -match '[\\/:*?"<>|]') { throw 'Invalid test name' }
    $lockPath = Join-Path $artifacts ("test-" + $key + ".running.lock")
    try {
        $lock = [IO.FileStream]::new($lockPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose)
    }
    catch [IO.IOException] { throw "Cannot lock $key. Check for another running test. $lockPath" }

    try {
        if ($ExtraArgs -contains '--import') {
            Initialize-GodotThemeFont $project $artifacts $GodotPath $TimeoutSeconds $ShowLog
        }
        if ($Selectors.Count) {
            $mode = if ($Special) { 'Special run using' } else { 'Clean run ignoring' }
            Write-Warning "$mode test selectors: $($Selectors -join ', ')"
        }
        $clear = if (!$Special) { $Selectors }
        Invoke-GodotProcess -Project $project -Artifacts $artifacts -GodotPath $GodotPath -Name $Name -ExtraArgs $ExtraArgs -TimeoutSeconds $TimeoutSeconds -ShowLog:$ShowLog -ClearSelectors $clear -RunInfo $RunInfo
    } finally {
        $lock.Dispose()
    }
}

function Invoke-GodotProcess {
    param($Project, $Artifacts, $GodotPath, $Name, $ExtraArgs, $TimeoutSeconds, [switch]$ShowLog, [string[]]$ClearSelectors, [hashtable]$RunInfo = @{})
    $process = $null
    $stdout = $null
    $stderr = $null
    try {
        $session = Join-Path $artifacts ("test-session-" + [guid]::NewGuid().ToString('N'))
        $RunInfo.Session = $session
        $stdoutPath = Join-Path $session "$Name.stdout.log"
        $stderrPath = Join-Path $session "$Name.stderr.log"
        $process = New-Object System.Diagnostics.Process
        $info = $process.StartInfo
        $info.FileName = (Get-Item -LiteralPath $GodotPath -ErrorAction Stop).FullName
        $info.WorkingDirectory = $project
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.WindowStyle = 'Hidden'
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        foreach ($key in $ClearSelectors) { $info.EnvironmentVariables.Remove($key) }
        foreach ($variable in 'APPDATA','LOCALAPPDATA') {
            $directory = Join-Path $session $variable
            [IO.Directory]::CreateDirectory($directory) | Out-Null
            $info.EnvironmentVariables[$variable] = $directory
        }
        $quoted = foreach ($arg in (@('--verbose','--path',$project) + $ExtraArgs)) {
            if ($arg.Contains('"')) { throw 'Invalid double quote in Godot argument' }
            '"' + $arg + '"'
        }
        $info.Arguments = $quoted -join ' '
        $stdout = [IO.File]::Open($stdoutPath,'CreateNew','Write','Read')
        $stderr = [IO.File]::Open($stderrPath,'CreateNew','Write','Read')
        Write-Output "Godot logs: $session"
        if (!$process.Start()) { throw "Could not start $GodotPath" }
        $RunInfo.Started = $true
        try {
            $outCopy = $process.StandardOutput.BaseStream.CopyToAsync($stdout)
            $errCopy = $process.StandardError.BaseStream.CopyToAsync($stderr)
            $finished = $process.WaitForExit($TimeoutSeconds * 1000)
        } finally {
            if (!$process.HasExited) {
                $process.Kill()
                $process.WaitForExit()
            }
        }
        [Threading.Tasks.Task]::WaitAll(@($outCopy, $errCopy))
        $stdout.Dispose()
        $stderr.Dispose()
        if (!$finished) {
            throw [TimeoutException]::new("$Name timed out after $TimeoutSeconds seconds. See $session")
        }
        Write-GodotCheckResult -Name $Name -ExitCode $process.ExitCode -StdoutPath $stdoutPath -StderrPath $stderrPath -ShowLog:$ShowLog
    } finally {
        if ($stdout) { $stdout.Dispose() }
        if ($stderr) { $stderr.Dispose() }
        if ($process) { $process.Dispose() }
    }
}
