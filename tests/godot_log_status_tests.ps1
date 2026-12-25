$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'godot_log_status.ps1')
$rootError = "ERROR: Failed to read the root certificate store.`r`n   at: get_system_ca_certificates (platform/windows/os_windows.cpp:2582)`r`n"
$builtin = "Loaded builtin CA certificates`r`nCHECKS PASSED`r`n"
$jsonFailure = 'PROLOGUE_ECONOMY {"checks":112,"directory":"res://artifacts/test","failures":1}'
$checkStack = @'
ERROR: wrong reward
   at: push_error (core/variant/variant_utility.cpp:1023)
   GDScript backtrace (most recent call first):
       [0] check (res://tests/save_actions_tests.gd:16)
'@
$cases = @(
    @{Name='JSON nonzero'; Code=0; Out=$jsonFailure; Err=''; Failed=$true; Assertion=$true; Fallback=$false},
    @{Name='JSON stderr'; Code=1; Out=''; Err='{"failures": 2, "checks": 13}'; Failed=$true; Assertion=$true; Fallback=$false},
    @{Name='JSON success'; Code=0; Out='MERCHANT ROAD {"checks": 11, "failures": 0}'; Err=''; Failed=$false; Fallback=$false},
    @{Name='nested diagnostic'; Code=0; Out='DEBUG {"checks":2,"test":{"failures":1}}'; Err=''; Failed=$false; Fallback=$false},
    @{Name='plain diagnostic'; Code=0; Out='REPORT {"failures":1}'; Err=''; Failed=$false; Fallback=$false},
    @{Name='mixed engine error'; Code=1; Out=$jsonFailure; Err='ERROR: Cannot open file'; Failed=$true; Assertion=$false; Fallback=$false},
    @{Name='mixed script error'; Code=0; Out='FAIL: bad'; Err='SCRIPT ERROR: Invalid access'; Failed=$true; Assertion=$false; Fallback=$false},
    @{Name='push_error assertion'; Code=1; Out=$jsonFailure; Err=$checkStack; Failed=$true; Assertion=$true; Fallback=$false},
    @{Name='unrelated push_error'; Code=1; Out=$jsonFailure; Err=$checkStack.Replace('check (','run ('); Failed=$true; Assertion=$false; Fallback=$false},
    @{Name='assertion plus confirmed fallback'; Code=1; Out=$builtin; Err=($rootError+'ERROR: FAIL: sample'); Failed=$true; Assertion=$true; Fallback=$true},
    @{Name='positive failure count'; Code=0; Out='SERVICE RESULT: 7 checks, 1 failures'; Err=''; Failed=$true; Fallback=$false},
    @{Name='T01 summary'; Code=0; Out='T01 CHECKS 2153; FAILURES 23'; Err=''; Failed=$true; Fallback=$false},
    @{Name='stderr summary'; Code=0; Out=''; Err='TEST: 3 checks; 1 failure; res://artifacts/'; Failed=$true; Fallback=$false},
    @{Name='failed shorthand'; Code=0; Out='1 failed'; Err=''; Failed=$true; Fallback=$false},
    @{Name='equals counts'; Code=0; Out='ROOT_SPIN_CHECKS=7 FAILURES=1 PLAYBACK_MS=123'; Err=''; Failed=$true; Fallback=$false},
    @{Name='colon counts'; Code=0; Out='Quest checks: 7, failures: 1; artifacts: x'; Err=''; Failed=$true; Fallback=$false},
    @{Name='space counts'; Code=0; Out='CURSOR CHECKS 9 FAILURES 1'; Err=''; Failed=$true; Fallback=$false},
    @{Name='zero and timing'; Code=0; Out='ROOT_SPIN_CHECKS=7 FAILURES=0 PLAYBACK_MS=123'; Err=''; Failed=$false; Fallback=$false},
    @{Name='no failures'; Code=0; Out='TEST: 21 checks, 0 failures'; Err=''; Failed=$false; Fallback=$false},
    @{Name='prose'; Code=0; Out='Handled 1 failure in a negative control'; Err=''; Failed=$false; Fallback=$false},
    @{Name='quiet tool'; Code=0; Out=''; Err=''; Failed=$false; Fallback=$false},
    @{Name='clean'; Code=0; Out='CHECKS PASSED'; Err=''; Failed=$false; Fallback=$false},
    @{Name='verified builtin fallback'; Code=0; Out=$builtin; Err=$rootError; Failed=$false; Fallback=$true},
    @{Name='missing fallback confirmation'; Code=0; Out=''; Err=$rootError; Failed=$true; Fallback=$false},
    @{Name='nonzero process exit'; Code=2; Out=$builtin; Err=$rootError; Failed=$true; Fallback=$true},
    @{Name='script error after fallback'; Code=0; Out=$builtin; Err=($rootError+'SCRIPT ERROR: broken script'); Failed=$true; Fallback=$true},
    @{Name='TLS handshake error after fallback'; Code=0; Out=$builtin; Err=($rootError+'ERROR: TLS handshake failed'); Failed=$true; Fallback=$true},
    @{Name='assertion on stdout'; Code=0; Out=($builtin+'FAIL: expected image'); Err=$rootError; Failed=$true; Fallback=$true},
    @{Name='same message from other source'; Code=0; Out=$builtin; Err=$rootError.Replace('platform/windows/os_windows.cpp','scripts/custom.gd'); Failed=$true; Fallback=$false},
    @{Name='LF line endings'; Code=0; Out=$builtin.Replace("`r",''); Err=$rootError.Replace("`r",''); Failed=$false; Fallback=$true},
    @{Name='unrelated engine error'; Code=0; Out=''; Err='ERROR: Cannot load texture'; Failed=$true; Fallback=$false}
)
foreach ($case in $cases) {
    $actual = Get-GodotLogStatus -ExitCode $case.Code -Stdout $case.Out -Stderr $case.Err
    if ($actual.Failed -ne $case.Failed -or $actual.CertificateFallback -ne $case.Fallback -or
        ($case.ContainsKey('Assertion') -and $actual.AssertionFailure -ne $case.Assertion)) {
        throw "Incorrect status: $($case.Name)"
    }
}
Write-Output "GODOT LOG CLASSIFICATION: $($cases.Count) cases passed"
