function Get-GodotLogStatus {
    param(
        [int]$ExitCode,
        [AllowEmptyString()][string]$Stdout,
        [AllowEmptyString()][string]$Stderr
    )

    # Preserve raw logs. Only classify this exact Windows startup failure when
    # Godot explicitly confirms that its verified-CA fallback was loaded.
    $hasBuiltinCertificates = $Stdout -match '(?m)^Loaded builtin CA certificates\r?$'
    $rootStoreError = '(?m)^ERROR: Failed to read the root certificate store\.\r?\n[ \t]+at: get_system_ca_certificates \(platform/windows/os_windows\.cpp:\d+\)\r?(?:\n|$)'
    $fallbackUsed = $hasBuiltinCertificates -and $Stderr -match $rootStoreError
    $effectiveErrors = $Stderr
    if ($fallbackUsed) {
        $effectiveErrors = [regex]::Replace($effectiveErrors, $rootStoreError, '')
    }
    $failed = $ExitCode -ne 0 -or ($Stdout + "`n" + $effectiveErrors) -match 'SCRIPT ERROR:|ERROR:|FAIL:'
    [pscustomobject]@{
        Failed = $failed
        CertificateFallback = $fallbackUsed
        ExitCode = $ExitCode
    }
}

# Keep raw engine logs for diagnosis without flooding the terminal on success.
function Write-GodotCheckResult {
    param([string]$Name, [int]$ExitCode, [string]$StdoutPath, [string]$StderrPath, [switch]$ShowLog)
    $stdout = Get-Content -LiteralPath $StdoutPath -Encoding UTF8 -Raw
    $stderr = Get-Content -LiteralPath $StderrPath -Encoding UTF8 -Raw
    $status = Get-GodotLogStatus -ExitCode $ExitCode -Stdout $stdout -Stderr $stderr
    if ($ShowLog) {
        Write-Output $stdout
        if ($stderr) { Write-Output $stderr }
    } elseif ($status.Failed) {
        ($stderr, $stdout) -split '\r?\n' | Where-Object { $_ -match 'ERROR:|FAIL:|\.gd:\d+|[1-9]\d* failures' } | Select-Object -First 12
    } else {
        $summary = $stdout -split '\r?\n' | Where-Object { $_ -match '(?i)checks|failures|passed|^.*_RESULT\b' -and $_ -notmatch 'res://|^Loading |^Completed load' } | Select-Object -Last 1
        if ($summary -and $summary.Length -lt 300) { Write-Output $summary }
        if ($stderr -match '(?m)^WARNING:') { Write-Warning "Godot warnings recorded in $StderrPath" }
        Write-Output "$Name passed."
    }
    if ($status.CertificateFallback) {
        Write-Warning 'Godot used its built-in CA certificates. Windows-only CA trust was not verified.'
    }
    if ($status.Failed) { throw "$Name failed (exit $ExitCode). See $StdoutPath and $StderrPath" }
}
