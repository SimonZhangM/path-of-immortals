param([string]$GodotPath = 'E:\games\Godot_v4.7.2-stable_win64.exe')
$ErrorActionPreference = 'Stop'
$parent = [IO.Path]::GetTempPath()
$base = Join-Path $parent ('poi-r-' + [guid]::NewGuid().ToString('N'))
$project = Join-Path $base 'mini project'
$tests = Join-Path $project 'tests'
$artifacts = Join-Path $project 'artifacts'
$outer = @{}
$script:passed = 0

function Assert-RunnerResult([bool]$Condition, [string]$Reason) {
    if (!$Condition) { throw $Reason }
    $script:passed++
}

function Assert-RunnerFailure([scriptblock]$Action, [string]$Pattern) {
    $reason = ''
    try { & $Action | Out-Null } catch { $reason = $_.Exception.Message }
    Assert-RunnerResult ($reason -match $Pattern) "Expected $Pattern, got '$reason'"
}

$probe = @'
extends SceneTree
func _initialize() -> void:
    var project := ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/")
    var roaming := OS.get_environment("APPDATA").replace("\\","/")
    var local := OS.get_environment("LOCALAPPDATA").replace("\\","/")
    var folder := roaming.get_base_dir()
    if not project.ends_with("/mini project") or not folder.begins_with(project + "/artifacts/test-session-"):
        push_error("Wrong project or profile")
        quit(1)
        return
    if local != folder.path_join("LOCALAPPDATA") or not OS.get_user_data_dir().replace("\\","/").begins_with(roaming + "/"):
        push_error("Wrong local or user directory")
        quit(1)
        return
    if OS.get_environment("POI_TEST_PROBE") != "retain" or FileAccess.file_exists("user://quick_save.json"):
        push_error("Lost environment or shared a slot")
        quit(1)
        return
    var file := FileAccess.open("user://quick_save.json",FileAccess.WRITE)
    file.store_string("fixture")
    file.close()
    print("RUNNER_PROBE ", OS.get_cmdline_user_args())
    quit(0)
'@

New-Item -ItemType Directory -Path $base | Out-Null
try {
    foreach ($name in 'APPDATA','LOCALAPPDATA','POI_TEST_PROBE','ELEMENT_LAYERS_ONLY') {
        $outer[$name] = [Environment]::GetEnvironmentVariable($name)
    }
    $env:APPDATA = Join-Path $base 'roaming'
    $env:LOCALAPPDATA = Join-Path $base 'local'
    $env:POI_TEST_PROBE = 'retain'
    $profilePath = Join-Path $env:APPDATA 'runner-probe'
    foreach ($path in $tests,$artifacts,$profilePath,$env:LOCALAPPDATA) {
        [IO.Directory]::CreateDirectory($path) | Out-Null
    }
    $protected = Join-Path $profilePath 'quick_save.json'
    $ignore = Join-Path $artifacts '.gdignore'
    [IO.File]::WriteAllText($protected, 'original')
    [IO.File]::WriteAllText($ignore, 'marker')
    foreach ($name in 'godot_test_session.ps1','godot_log_status.ps1','run.ps1','run_t01.ps1','run_regression.ps1') {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $tests
    }
    [IO.File]::WriteAllLines((Join-Path $project 'project.godot'), [string[]]@(
        'config_version=5','[application]','config/name="runner-probe"',
        'config/use_custom_user_dir=true','config/custom_user_dir_name="runner-probe"'
    ))
    foreach ($name in 'map_travel_tests','armor_pool_tests','tudimiao_mutual_aid_tests') {
        [IO.File]::WriteAllText((Join-Path $tests "$name.gd"), $probe)
    }
    $single = Join-Path $tests 'run_t01.ps1'
    $batch = Join-Path $tests 'run.ps1'
    $grouped = Join-Path $tests 'run_regression.ps1'
    $path = 'res://tests/tudimiao_mutual_aid_tests.gd'
    $flight = @{ GodotPath = $GodotPath; TimeoutSeconds = 20 }
    Assert-RunnerFailure { & $single @flight -Import -Script $path } 'Import runs alone'
    Assert-RunnerFailure { & $single @flight -Special } 'explicit Script'
    $output = & $single @flight -Script $path -ShowLog -LayoutOnly 3>$null | Out-String
    Assert-RunnerResult ($output -match 'RUNNER_PROBE.*--layout-only') 'ShowLog or LayoutOnly failed'
    & $batch @flight 3>$null | Out-Null
    $sessions = @(Get-ChildItem -LiteralPath $artifacts -Directory -Filter 'test-session-*')
    Assert-RunnerResult ($sessions.Count -eq 3) 'Each process needs a fresh session'
    foreach ($folder in $sessions) {
        $log = @(Get-ChildItem -LiteralPath $folder.FullName -Filter '*.stdout.log')
        Assert-RunnerResult ($log.Count -eq 1 -and [IO.File]::ReadAllText($log[0].FullName).Contains('RUNNER_PROBE')) 'Missing isolated log'
    }
    $lock = [IO.FileStream]::new((Join-Path $artifacts 'test-map_travel_tests.running.lock'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None,4096,[IO.FileOptions]::DeleteOnClose)
    try {
        Assert-RunnerFailure { & $single @flight -Script 'res://tests/map_travel_tests.gd' } 'Cannot lock'
        Assert-RunnerFailure { & $batch @flight } 'Cannot lock'
    } finally { $lock.Dispose() }
    $env:ELEMENT_LAYERS_ONLY = '1'
    $modeProbe = $probe.Replace('    quit(0)', '    print("SELECTOR=",OS.get_environment("ELEMENT_LAYERS_ONLY"),"!"); quit(0)')
    [IO.File]::WriteAllText((Join-Path $tests 't01_integration_tests.gd'), $modeProbe)
    $normal = & $single @flight -ShowLog 3>$null | Out-String
    $special = & $single @flight -Special -Script 'res://tests/t01_integration_tests.gd' -ShowLog 3>$null | Out-String
    Assert-RunnerResult ($normal -match 'SELECTOR=!' -and $special -match 'SELECTOR=1!' -and $env:ELEMENT_LAYERS_ONLY -eq '1') 'Selector leaked, lost or changed in parent'
    # Fail both base tests, run through the last independent check, then report both.
    $failureProbe = $probe.Replace('    quit(0)', '    print("SAMPLE: 7 checks, 1 failure"); quit(0)')
    [IO.File]::WriteAllText((Join-Path $tests 'map_travel_tests.gd'), $failureProbe)
    $jsonProbe = $probe.Replace('    quit(0)', '    print("RESULT ",JSON.stringify({"checks":7,"failures":1})); quit(0)')
    [IO.File]::WriteAllText((Join-Path $tests 'armor_pool_tests.gd'), $jsonProbe)
    foreach ($name in 'map_player_smoke','player_level_animation_tests','map_header_smoke','map_loadout_smoke','map_formation_smoke','support_effects_tests','damage_toxin_tests','map_event_tests','map_exit_dialog_tests','unified_startup_tests','retreat_exit_smoke') {
        [IO.File]::WriteAllText((Join-Path $tests "$name.gd"), $probe)
    }
    $sceneDir = Join-Path $project 'scenes/main'
    [IO.Directory]::CreateDirectory($sceneDir) | Out-Null
    [IO.File]::WriteAllLines((Join-Path $sceneDir 'main.tscn'), [string[]]@('[gd_scene format=3]', '[node name="Smoke" type="Node"]'))
    Assert-RunnerFailure { & $batch @flight -Full 3>$null } 'Failed Godot checks: map-travel, armor-pool'
    Assert-RunnerResult (@(Get-ChildItem -LiteralPath $artifacts -Recurse -Filter 'retreat-exit.stdout.log').Count -eq 1) 'Full stopped before the last check'
    Assert-RunnerFailure { & $single @flight -Script 'res://tests/armor_pool_tests.gd' 3>$null } 'failed \(exit 0\)'
    $mixed = $failureProbe.Replace('    print("SAMPLE:', '    var absent = load("res://missing.tres"); print("SAMPLE:')
    [IO.File]::WriteAllText((Join-Path $tests 'map_travel_tests.gd'), $mixed)
    Assert-RunnerFailure { & $batch @flight -Full 3>$null } 'map-travel failed'
    Assert-RunnerResult (@(Get-ChildItem -LiteralPath $artifacts -Recurse -Filter 'retreat-exit.stdout.log').Count -eq 1) 'Mixed resource errors were treated as ordinary assertions'
    $bad = Join-Path $tests 'failure.gd'
    $failPath = 'res://tests/failure.gd'
    [IO.File]::WriteAllLines($bad, [string[]]@('extends SceneTree','func _initialize():','    push_error("probe")','    quit(0)'))
    Assert-RunnerFailure { & $single @flight -Script $failPath 3>$null } 'failed \(exit 0\)'
    [IO.File]::WriteAllLines($bad, [string[]]@('extends SceneTree','func _initialize():','    quit(7)'))
    Assert-RunnerFailure { & $single @flight -Script $failPath 3>$null } 'failed \(exit 7\)'
    [IO.File]::WriteAllText($bad, 'extends SceneTree')
    Assert-RunnerFailure { & $single -GodotPath $GodotPath -Script $failPath -TimeoutSeconds 1 } 'timed out'
    $catalog = Join-Path $tests 'regression.tsv'
    $rows = @("Group`tFile") + @(Get-ChildItem -LiteralPath $tests -Filter '*.gd' | ForEach-Object { "Smoke`t" + $_.Name })
    [IO.File]::WriteAllLines($catalog, [string[]]($rows + $rows[1]))
    Assert-RunnerFailure { & $grouped } 'duplicate suite'
    [IO.File]::WriteAllLines($catalog, [string[]]($rows[0..($rows.Count-2)]))
    Assert-RunnerFailure { & $grouped } 'inventory mismatch'
    [IO.File]::WriteAllLines($catalog, [string[]]$rows)
    Assert-RunnerFailure { & $grouped -Only missing.gd } 'Unknown suite'
    Assert-RunnerFailure { & $grouped -GodotPath $GodotPath -TimeoutSeconds 1 -Only failure.gd,t01_integration_tests.gd 3>$null } 'Incomplete or failed'
    $summary = Import-Csv -LiteralPath (Get-ChildItem -LiteralPath $artifacts -Filter 'regression-*.csv').FullName
    Assert-RunnerResult ($summary.Count -eq 2 -and $summary[0].Status -eq 'Timeout' -and $summary[1].Status -eq 'Skipped' -and $summary[1].Reason) 'Timeout and skipped results lost'
    [IO.File]::WriteAllText($bad, $probe)
    & $single @flight -Script $failPath 3>$null | Out-Null
    # Real theme and font, without importing the whole game. A missing
    # source must stop bootstrap, leave the settings intact and release the lock.
    $root = Split-Path -Parent $PSScriptRoot
    $font = 'assets/fonts/HarmonyOS_Sans_SC_Regular.ttf'
    $theme = 'data/ui/global_tooltip_theme.tres'
    $config = Join-Path $project 'project.godot'
    [IO.File]::AppendAllText($config, [Environment]::NewLine + '[gui]' + [Environment]::NewLine + 'theme/custom="res://' + $theme + '"' + [Environment]::NewLine)
    $original = (Get-FileHash -LiteralPath $config).Hash
    foreach ($relative in $theme,"$font.import",$font) {
        $copy = Join-Path $project $relative
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($copy)) | Out-Null
        if ($relative -eq $font) {
            Assert-RunnerFailure { & $single @flight -Import } 'HarmonyOS_Sans_SC_Regular\.ttf'
            Assert-RunnerResult ((Get-FileHash -LiteralPath $config).Hash -eq $original) 'Import failure changed project.godot'
        }
        [IO.File]::Copy((Join-Path $root $relative), $copy)
    }
    $cold = & $single @flight -Import 3>$null | Out-String
    Assert-RunnerResult ($cold -match 'theme-font passed' -and $cold -match 't01-import passed') 'Cold theme import failed'
    Assert-RunnerResult (!(Test-Path -LiteralPath "$catalog.import") -and
        !(Get-ChildItem -LiteralPath $tests -Filter 'regression.*.translation')) 'Godot imported the inventory as a game resource'
    Assert-RunnerResult ((Get-FileHash -LiteralPath $config).Hash -eq $original -and
        !(Get-ChildItem -LiteralPath (Join-Path $project '.godot') -Filter 'test-font-*')) 'Import changed settings or left a staging directory'
    Assert-RunnerResult ([IO.File]::ReadAllText($protected) -eq 'original') 'Outer save changed'
    Assert-RunnerResult ([IO.File]::ReadAllText($ignore) -eq 'marker') 'Existing .gdignore changed'
    Assert-RunnerResult ($env:APPDATA -eq (Join-Path $base 'roaming') -and $env:LOCALAPPDATA -eq (Join-Path $base 'local')) 'Parent profile changed'
    Write-Output "RUNNER_ISOLATION: $script:passed checks passed"
} finally {
    foreach ($name in $outer.Keys) { [Environment]::SetEnvironmentVariable($name, $outer[$name]) }
    $actual = (Get-Item -LiteralPath $base).FullName
    if ($actual -ne $base -or (Split-Path $actual -Leaf) -notmatch '^poi-r-[0-9a-f]{32}$') { throw 'Unexpected temporary path' }
    Remove-Item -LiteralPath $actual -Recurse -Force
}
