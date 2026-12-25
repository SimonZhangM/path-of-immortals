function Test-GodotJsonFailure([string]$Log) {
    # Match only a complete result object (optionally preceded by a suite name).
    # A nested diagnostic or a quoted example is not a result.
    $pattern = '(?m)^[ \t]*(?:[A-Z][A-Z0-9_ ]*:?[ \t]+)?(?<result>\{[^\r\n]*"failures"[ \t]*:[^\r\n]*\})[ \t]*\r?$'
    foreach ($match in [regex]::Matches($Log, $pattern)) {
        try { $result = ConvertFrom-Json -InputObject $match.Groups['result'].Value -ErrorAction Stop }
        catch { continue }
        if (($result.checks -is [long] -or $result.checks -is [int]) -and
            ($result.failures -is [long] -or $result.failures -is [int]) -and
            $result.checks -ge 0 -and $result.failures -gt 0) { return $true }
    }
    return $false
}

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
    $log = $Stdout + [Environment]::NewLine + $effectiveErrors
    # Require a result line, not prose mentioning expected failures.
    # Cover both '7 checks, 1 failure' and 'ROOT_CHECKS=7 FAILURES=1'.
    $checks = '(?:\d+[ \t]+checks?|checks?[ \t]*[:=]?[ \t]*\d+)'
    $count = '(?:[1-9]\d*[ \t]+(?:failures?|failed)|failures?(?:[ \t]*[:=][ \t]*|[ \t]+)[1-9]\d*)'
    $prefix = "(?:[^\r\n]*?(?:\b|_)$checks[ \t]*[,;|]?[ \t]*|[^\r\n]*\bRESULT[ \t]*:[ \t]*)?"
    $summary = "(?im)^[ \t]*$prefix$count[ \t]*(?:[;,.|][ \t]*[^\r\n]*|PLAYBACK_MS=\d+)?\r?$"
    $reportedFailure = $log -match $summary -or (Test-GodotJsonFailure $log)
    $failed = $ExitCode -ne 0 -or $reportedFailure -or $log -match 'SCRIPT ERROR:|ERROR:|FAIL:'
    # Only a known assertion may be aggregated by -Full. Some GDScript
    # helpers use push_error(label) without a FAIL prefix. Require their
    # actual check() stack frame as well as a failed result in that case.
    $other = [regex]::Replace($log, '(?m)^ERROR: FAIL:', '')
    if ($reportedFailure) {
        $assertion = '(?m)^ERROR: [^\r\n]*\r?\n[ \t]+at: push_error \([^\r\n]*\)\r?\n[ \t]+GDScript backtrace \(most recent call first\):\r?\n[ \t]+\[0\] _?check \(res://tests/'
        $other = [regex]::Replace($other, $assertion, '')
    }
    [pscustomobject]@{
        Failed = $failed
        AssertionFailure = ($ExitCode -in 0,1) -and ($reportedFailure -or $log -match '(?m)^(?:ERROR: )?FAIL:') -and $other -notmatch 'ERROR:'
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
        ($stderr, $stdout) -split '\r?\n' | Where-Object { $_ -match 'ERROR:|FAIL:|\.gd:\d+|[1-9]\d* fail|FAILURES?"?[\s:=]+[1-9]' } | Select-Object -First 12
    } else {
        $summary = $stdout -split '\r?\n' | Where-Object { $_ -match '(?i)checks|failures|passed|^.*_RESULT\b' -and $_ -notmatch 'res://|^Loading |^Completed load' } | Select-Object -Last 1
        if ($summary -and $summary.Length -lt 300) { Write-Output $summary }
        if ($stderr -match '(?m)^WARNING:') { Write-Warning "Godot warnings recorded in $StderrPath" }
        Write-Output "$Name passed."
    }
    if ($status.CertificateFallback) {
        Write-Warning 'Godot used its built-in CA certificates. Windows-only CA trust was not verified.'
    }
    if ($status.Failed) {
        $failure = [System.Exception]::new("$Name failed (exit $ExitCode). See $StdoutPath and $StderrPath")
        $failure.Data['AssertionFailure'] = $status.AssertionFailure
        throw $failure
    }
}
