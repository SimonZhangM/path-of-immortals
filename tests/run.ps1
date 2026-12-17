param(
    [string]$GodotPath = 'E:\games\Godot_v4.7.2-stable_win64.exe',
    [switch]$Full,
    [switch]$Import,
    [switch]$Render,
    [switch]$ShowLog
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'godot_log_status.ps1')
$projectPath = Split-Path -Parent $PSScriptRoot
$artifactPath = Join-Path $projectPath 'artifacts'
New-Item -ItemType Directory -Force -Path $artifactPath | Out-Null
New-Item -ItemType File -Force -Path (Join-Path $artifactPath '.gdignore') | Out-Null
if (-not (Test-Path -LiteralPath $GodotPath)) {
    throw "Godot executable not found: $GodotPath. Use -GodotPath to specify it."
}

function Invoke-GodotCheck {
    param([string]$Name, [string[]]$ExtraArgs)
    $stdoutPath = Join-Path $artifactPath "$Name.stdout.log"
    $stderrPath = Join-Path $artifactPath "$Name.stderr.log"
    # Start-Process waits correctly for the Windows GUI executable as well.
    $engineArgs = @('--verbose', '--path', ('"' + $projectPath + '"')) + $ExtraArgs
    $run = Start-Process -FilePath $GodotPath -ArgumentList $engineArgs -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
    $null = $run.Handle
    if (-not $run.WaitForExit(60000)) {
        Stop-Process -Id $run.Id
        throw "$Name timed out; see $artifactPath"
    }
    if ($null -eq $run.ExitCode) { throw "$Name exit code unavailable" }
    Write-GodotCheckResult -Name $Name -ExitCode $run.ExitCode -StdoutPath $stdoutPath -StderrPath $stderrPath -ShowLog:$ShowLog
}

# Keep batch smoke checks independent of the player's save directory.
$oldRoaming = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
$session = Join-Path $artifactPath ("test-session-" + [guid]::NewGuid().ToString('N'))
try {
    $env:APPDATA = Join-Path $session 'roaming'
    $env:LOCALAPPDATA = Join-Path $session 'local'
    New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    if ($Import) {
        Invoke-GodotCheck -Name 'import' -ExtraArgs @('--headless', '--editor', '--import', '--quit')
    }
    Invoke-GodotCheck -Name 'map-travel' -ExtraArgs @('--headless', '--script', 'res://tests/map_travel_tests.gd')
    Invoke-GodotCheck -Name 'armor-pool' -ExtraArgs @('--headless', '--script', 'res://tests/armor_pool_tests.gd')
    if ($Full) {
        Invoke-GodotCheck -Name 'map-player' -ExtraArgs @('--headless', '--script', 'res://tests/map_player_smoke.gd')
        Invoke-GodotCheck -Name 'map-player-animation' -ExtraArgs @('--headless', '--script', 'res://tests/player_level_animation_tests.gd')
        Invoke-GodotCheck -Name 'map-header' -ExtraArgs @('--headless', '--script', 'res://tests/map_header_smoke.gd')
        Invoke-GodotCheck -Name 'map-loadout' -ExtraArgs @('--headless', '--script', 'res://tests/map_loadout_smoke.gd')
        Invoke-GodotCheck -Name 'map-formation' -ExtraArgs @('--headless', '--script', 'res://tests/map_formation_smoke.gd')
        Invoke-GodotCheck -Name 'support-effects' -ExtraArgs @('--headless', '--script', 'res://tests/support_effects_tests.gd')
        Invoke-GodotCheck -Name 'damage-toxin' -ExtraArgs @('--headless', '--script', 'res://tests/damage_toxin_tests.gd')
        Invoke-GodotCheck -Name 'map-events' -ExtraArgs @('--headless', '--script', 'res://tests/map_event_tests.gd')
        Invoke-GodotCheck -Name 'map-exit-dialog' -ExtraArgs @('--headless', '--script', 'res://tests/map_exit_dialog_tests.gd')
        Invoke-GodotCheck -Name 'startup' -ExtraArgs @('--headless', '--quit-after', '5', '--', '--loadout-save=')
        Invoke-GodotCheck -Name 'battle-startup' -ExtraArgs @('--headless', 'res://scenes/main/main.tscn', '--quit-after', '5', '--', '--loadout-save=')
        Invoke-GodotCheck -Name 'retreat-exit' -ExtraArgs @('--headless', '--script', 'res://tests/retreat_exit_smoke.gd')
    }
    if ($Render) {
        Invoke-GodotCheck -Name 'map-editor' -ExtraArgs @('--editor', 'res://scenes/maps/qingshihewan_layout.tscn', '--quit-after', '120')
        Invoke-GodotCheck -Name 'map-player-render' -ExtraArgs @('--script', 'res://tests/map_player_smoke.gd')
        Invoke-GodotCheck -Name 'map-header-render' -ExtraArgs @('--script', 'res://tests/map_header_smoke.gd')
        Invoke-GodotCheck -Name 'map-loadout-render' -ExtraArgs @('--script', 'res://tests/map_loadout_smoke.gd')
        Invoke-GodotCheck -Name 'map-formation-render' -ExtraArgs @('--script', 'res://tests/map_formation_smoke.gd')
    }
    Write-Output 'Selected Godot checks passed.'
} finally {
    $env:APPDATA = $oldRoaming
    $env:LOCALAPPDATA = $oldLocal
}
