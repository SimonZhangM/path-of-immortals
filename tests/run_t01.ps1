param([string]$Script = 'res://tests/t01_integration_tests.gd', [switch]$Import, [switch]$Render, [switch]$ShowLog, [switch]$LayoutOnly,
    [string]$GodotPath = 'E:\games\Godot_v4.7.2-stable_win64.exe',
    [ValidateRange(1,3600)][int]$TimeoutSeconds = 120, [switch]$Special, [hashtable]$RunInfo = @{})
$ErrorActionPreference = 'Stop'
if ($Import -and ($PSBoundParameters.ContainsKey('Script') -or $Special -or $LayoutOnly)) {
    throw 'Import runs alone. Run the requested script separately after import.'
}
if ($Special -and !$PSBoundParameters.ContainsKey('Script')) { throw 'Special requires an explicit Script.' }
if ($Import -and !$PSBoundParameters.ContainsKey('TimeoutSeconds')) { $TimeoutSeconds = 600 }
if ($LayoutOnly -and ($Import -or $Script -cne 'res://tests/tudimiao_mutual_aid_tests.gd')) {
    throw 'LayoutOnly requires the mutual aid test script without Import.'
}
if (!$Import -and !$PSBoundParameters.ContainsKey('Script')) {
    Write-Output 'Running the historical T01 combat suite. Use -Script to select a specific test.'
}
. (Join-Path $PSScriptRoot 'godot_test_session.ps1')
$arguments = @()
if (-not $Render) { $arguments += '--headless' }
else { $arguments += @('--rendering-method', 'gl_compatibility', '--display-driver', 'windows', '--windowed', '--resolution', '1920x1080') }
if ($Import) { $arguments += @('--editor', '--import', '--quit') }
else { $arguments += @('--script', $Script) }
if ($LayoutOnly) { $arguments += @('--', '--layout-only') }
$label = if ($Import) { 't01-import' } else { [System.IO.Path]::GetFileNameWithoutExtension($Script) }
Invoke-IsolatedGodotCheck -GodotPath $GodotPath -Name $label -ExtraArgs $arguments -TimeoutSeconds $TimeoutSeconds -ShowLog:$ShowLog -Special:$Special -RunInfo $RunInfo
