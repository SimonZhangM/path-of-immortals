param(
    [string]$GodotPath = 'E:\games\Godot_v4.7.2-stable_win64.exe',
    [switch]$Full,
    [switch]$Import,
    [switch]$Render,
    [ValidateRange(1,3600)][int]$TimeoutSeconds = 120,
    [switch]$ShowLog
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'godot_test_session.ps1')

$failedChecks = [System.Collections.Generic.List[string]]::new()
$selectors = @(Get-GodotTestSelectors)
$importTimeout = if ($PSBoundParameters.ContainsKey('TimeoutSeconds')) { $TimeoutSeconds } else { 600 }
function Invoke-GodotCheck {
    param([string]$Name, [string[]]$ExtraArgs)
    $limit = if ($Name -eq 'import') { $importTimeout } else { $TimeoutSeconds }
    try {
        Invoke-IsolatedGodotCheck -GodotPath $GodotPath -Name $Name -ExtraArgs $ExtraArgs -TimeoutSeconds $limit -ShowLog:$ShowLog -Selectors $selectors
    } catch {
        if (!$Full -or $Name -eq 'import' -or !$_.Exception.Data['AssertionFailure']) { throw }
        $failedChecks.Add($Name)
        Write-Warning $_.Exception.Message
    }
}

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
    Invoke-GodotCheck -Name 'startup' -ExtraArgs @('--headless', '--script', 'res://tests/unified_startup_tests.gd', '--', '--smoke-startup', '--loadout-save=')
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
if ($failedChecks.Count) {
    throw ("Failed Godot checks: " + ($failedChecks -join ', '))
}
Write-Output 'Selected Godot checks passed.'
