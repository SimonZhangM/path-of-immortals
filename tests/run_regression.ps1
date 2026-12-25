# Windows PowerShell 5.1. With no selection, validate the inventory only.
[CmdletBinding()]
param(
    [ValidateSet('Smoke','Core','Story','Input','Render','Special')]
    [string[]]$Group,
    [string[]]$Only,
    [switch]$List,
    [switch]$LayoutOnly,
    [string]$GodotPath = 'E:\games\Godot_v4.7.2-stable_win64.exe',
    [ValidateRange(1,3600)][int]$TimeoutSeconds = 120
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
# Godot imports .csv files as translation resources. Keep this inventory as TSV.
$catalog = @(Import-Csv -LiteralPath (Join-Path $PSScriptRoot 'regression.tsv') -Delimiter "`t" -Encoding UTF8)
$entries = @{}
foreach ($row in $catalog) {
    if ($row.Group -cnotin 'Smoke','Core','Story','Input','Render','Special' -or
        $row.File -cnotmatch '^\w+\.gd$|^test_\w+\.py$|^\w+_tests\.ps1$' -or $entries.ContainsKey($row.File)) {
        throw "Invalid or duplicate suite: $($row.File) ($($row.Group))"
    }
    $entries[$row.File] = $row
}
# Helpers and archived scripts are not standalone suites. Include nonstandard
# names such as armor_equipment_limits.gd and inherited SceneTree scripts.
$files = @(Get-ChildItem -LiteralPath $PSScriptRoot -File | Where-Object {
    $_.Name -match '\.gd$|^test_.*\.py$|_tests\.ps1$' -and $_.Name -ne 'legacy_combat_fixture.gd'
})
$diff = Compare-Object -ReferenceObject @($files.Name) -DifferenceObject @($entries.Keys) -CaseSensitive
if ($diff) {
    throw "Regression inventory mismatch (disk <=, manifest =>): $(($diff | ForEach-Object { $_.InputObject + ' ' + $_.SideIndicator }) -join ', ')"
}
if ($Group -and $Only) { throw 'Choose Group or Only, not both.' }
foreach ($name in $Only) {
    if (!$entries.ContainsKey($name)) { throw "Unknown suite: $name" }
}
if ($LayoutOnly -and ($Only.Count -ne 1 -or $Only[0] -ne 'tudimiao_mutual_aid_tests.gd')) {
    throw 'LayoutOnly requires -Only tudimiao_mutual_aid_tests.gd'
}
$selected = @($catalog | Where-Object { (!$Group -or $_.Group -in $Group) -and (!$Only -or $_.File -in $Only) })
if (!$selected.Count) { throw 'Empty selection' }
Write-Output "Regression inventory: $($catalog.Count) suites"
if ($List) { $selected | Format-Table Group,File -AutoSize; return }
if (!$Group -and !$Only) {
    $catalog | Group-Object Group | Select-Object Name,Count
    return
}

$artifacts = Join-Path $project 'artifacts'
[IO.Directory]::CreateDirectory($artifacts) | Out-Null
$report = Join-Path $artifacts ('regression-' + [guid]::NewGuid().ToString('N') + '.csv')
$results = foreach ($row in $selected) {
    $mode = if ($LayoutOnly) { 'RenderLayout' } elseif ($row.Group -eq 'Render') { 'Render' }
            elseif ($row.File.EndsWith('.gd')) { 'Headless' } else { 'Tool' }
    [pscustomobject]@{ File=$row.File; Group=$row.Group; Mode=$mode; Status='Pending'; Started=$false; Reason=''; Session='' }
}
$results = @($results)
Write-Output "Regression report: $report"
$results | Export-Csv -LiteralPath $report -Encoding UTF8 -NoTypeInformation
$stopReason = ''
foreach ($item in $results) {
    if ($stopReason) {
        $item.Status = 'Skipped'
        $item.Reason = $stopReason
        continue
    }
    $file = Join-Path $PSScriptRoot $item.File
    $info = @{}
    try {
        Write-Output "Checking $($item.File) [$($item.Mode)]"
        if ($item.Mode -ne 'Tool') {
            # These source sheets are local-only. Never silently substitute
            # the generated game data for an independent reference.
            foreach ($match in [regex]::Matches([IO.File]::ReadAllText($file), 'res://(docs/sources/[^"]+\.json)"')) {
                $source = $match.Groups[1].Value
                if (![IO.File]::Exists((Join-Path $project $source))) {
                    $item.Status = 'Skipped'
                    $item.Reason = "Missing local input: $source"
                    Write-Warning "$($item.File) skipped. $($item.Reason)"
                    break
                }
            }
            if ($item.Status -eq 'Skipped') { continue }
            $render = $item.Group -eq 'Render'
            & (Join-Path $PSScriptRoot 'run_t01.ps1') -Script ('res://tests/' + $item.File) -Render:$render -LayoutOnly:$LayoutOnly -GodotPath $GodotPath -TimeoutSeconds $TimeoutSeconds -RunInfo $info
        } elseif ($item.File.EndsWith('.py')) {
            $info.Started = $true
            & python -B -X utf8 $file
            if ($LASTEXITCODE -ne 0) { throw "Python exited $LASTEXITCODE" }
        } else {
            $info.Started = $true
            if ($item.File -eq 'runner_isolation_tests.ps1') { & $file -GodotPath $GodotPath }
            else { & $file }
        }
        if (!$info.Started) { throw 'Suite did not start' }
        $item.Status = 'Passed'
    } catch {
        $item.Status = if ($_.Exception -is [TimeoutException]) { 'Timeout' } else { 'Failed' }
        $item.Reason = $_.Exception.Message
        Write-Warning $item.Reason
        if (!$_.Exception.Data['AssertionFailure']) { $stopReason = "Stopped after $($item.File)" }
    } finally {
        $item.Started = [bool]$info.Started
        $item.Session = $info.Session
        $results | Export-Csv -LiteralPath $report -Encoding UTF8 -NoTypeInformation
    }
}
$results | Export-Csv -LiteralPath $report -Encoding UTF8 -NoTypeInformation
$counts = foreach ($state in 'Passed','Failed','Timeout','Skipped') {
    "$state=$(@($results | Where-Object Status -eq $state).Count)"
}
Write-Output "Selected=$($results.Count) Started=$(@($results | Where-Object Started).Count) $($counts -join ' ')"
if (@($results | Where-Object Status -ne 'Passed').Count) { throw "Incomplete or failed regression. See $report" }
