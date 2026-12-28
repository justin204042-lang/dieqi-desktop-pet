param(
    [switch]$IncludeLive,
    [switch]$IncludeVoice,
    [string]$PowerShellExe = ""
)

# 蝶祈桌宠测试入口。非真实 API 的测试全部写入隔离的测试数据目录，不碰正式用户数据。
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
$main = Join-Path $root "app\dieqi-pet.ps1"
if ([string]::IsNullOrWhiteSpace($PowerShellExe)) {
    $command = Get-Command "pwsh.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $command) { $PowerShellExe = $command.Source }
}
if ([string]::IsNullOrWhiteSpace($PowerShellExe)) { $PowerShellExe = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe" }
$testData = Join-Path $root "tests\.test-data"
if (Test-Path -LiteralPath $testData) { Remove-Item -LiteralPath $testData -Recurse -Force -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force -Path $testData | Out-Null

$tests = @("ActionCatalogTest", "ActionDirectiveTest", "ActionSmokeTest", "EmptyStateSmokeTest", "CommandParseTest", "ContextSpeechTest", "MemoryTest", "AssistantPlanTest", "ScreenAwarenessTest", "WebSearchTest", "SmokeTest", "SettingsSmokeTest", "TodoSmokeTest", "ReminderSmokeTest", "DialogSmokeTest", "CountdownBubbleSmokeTest", "MemoryManagerSmokeTest", "UiScreensTest")
if ($IncludeVoice) { $tests += @("VoiceSmokeTest", "IdleSpeechSmokeTest") }
$results = @()
foreach ($test in $tests) {
    $started = Get-Date
    Write-Host "`n===== $test ====="
    & $PowerShellExe -NoProfile -STA -ExecutionPolicy Bypass -File $main "-$test" -DataDirectory $testData
    $code = $LASTEXITCODE
    $seconds = [Math]::Round(((Get-Date) - $started).TotalSeconds, 1)
    $results += [pscustomobject]@{ Test = $test; ExitCode = $code; Seconds = $seconds }
    Write-Host ">>> $test exit=$code (${seconds}s)"
}
if ($IncludeLive) {
    foreach ($test in @("ConversationSmokeTest", "QuickChatSmokeTest", "WebSearchSmokeTest")) {
        $started = Get-Date
        Write-Host "`n===== $test (LIVE API) ====="
        & $PowerShellExe -NoProfile -STA -ExecutionPolicy Bypass -File $main "-$test"
        $code = $LASTEXITCODE
        $seconds = [Math]::Round(((Get-Date) - $started).TotalSeconds, 1)
        $results += [pscustomobject]@{ Test = $test; ExitCode = $code; Seconds = $seconds }
        Write-Host ">>> $test exit=$code (${seconds}s)"
    }
}
Write-Host "`n===== SUMMARY ====="
$results | Format-Table -AutoSize | Out-String | Write-Host
$failed = @($results | Where-Object { $_.ExitCode -ne 0 })
if ($failed.Count -gt 0) {
    Write-Host "FAILED: $($failed.Count) test(s): $((@($failed | ForEach-Object { $_.Test })) -join ', ')"
    exit 1
}
Write-Host "ALL TESTS PASSED ($($results.Count))"
exit 0
