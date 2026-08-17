<#
.SYNOPSIS
    Polling wrapper for the Hafsa Friendship Loop.

.DESCRIPTION
    Reusable interval poller for the Friendship Loop project. On each
    iteration it:
      1. Checks for a stop condition (stop file, or a terminal state already
         recorded in progress.md).
      2. Enforces the maximum of 5 follow-up attempts before invoking work.
      3. Invokes the configured agent command, which is responsible for the
         actual SEND / MONITOR / DETECT / REPLY / FOLLOW UP steps against
         Gmail (via the Gmail MCP connection) and for updating progress.md
         with real state (status, attempt_count, thread_id, resolution,
         message history).
      4. Appends a wrapper-level log line to progress.md recording that the
         iteration ran.

    This script does not itself talk to Gmail and does not decide what
    counts as a reply or a resolution — that judgment, and the underlying
    Gmail reads/writes, belong to the agent command it invokes. The wrapper
    only enforces polling cadence, the stop condition, and the hard cap on
    follow-up attempts.

.PARAMETER Command
    The command line to execute on each iteration (the agent/runner that
    reads friendship-loop-goal.md and progress.md and performs the actual
    Gmail work). Required — no default, since it is project/environment
    specific and must not be hardcoded here.

.PARAMETER IntervalSeconds
    Seconds to wait between iterations. Default: 60 (1 minute, per the
    Friendship Loop polling requirement).

.PARAMETER MaxFollowUpAttempts
    Maximum number of follow-up attempts before the loop stops itself.
    Default: 5.

.PARAMETER MaxIterations
    Optional hard cap on total iterations regardless of attempt_count.
    Default: 0 (unlimited — rely on the stop file, terminal state, or the
    follow-up cap instead).

.PARAMETER StopFile
    If this file exists at the start of an iteration, the loop exits
    cleanly. Default: .stop in the project root.

.PARAMETER GoalFile
    Path to the goal specification the agent command should read.
    Default: friendship-loop-goal.md in the project root.

.PARAMETER ProgressFile
    Path to the persistent state file. Default: progress.md in the project
    root.

.EXAMPLE
    ./goal-loop.ps1 -Command "opencode run --config opencode.json"
#>

param(
    [string]$Command = "",
    [int]$IntervalSeconds = 60,
    [int]$MaxFollowUpAttempts = 5,
    [int]$MaxIterations = 0,
    [string]$StopFile = (Join-Path $PSScriptRoot ".stop"),
    [string]$GoalFile = (Join-Path $PSScriptRoot "friendship-loop-goal.md"),
    [string]$ProgressFile = (Join-Path $PSScriptRoot "progress.md")
)

function Get-ProgressField {
    param(
        [string]$FieldName
    )
    $pattern = "-\s\*\*${FieldName}:\*\*\s*``?([^`]+?)``?\s*$"
    $lines = Get-Content -Path $ProgressFile -ErrorAction SilentlyContinue
    foreach ($line in $lines) {
        if ($line -match $pattern) {
            return $Matches[1].Trim()
        }
    }
    return $null
}

function Write-HistoryEntry {
    param(
        [int]$Iteration,
        [string]$WrapperState,
        [string]$Notes
    )
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "- [$timestamp] iteration=$Iteration wrapper_state=$WrapperState notes=`"$Notes`""
    Add-Content -Path $ProgressFile -Value $line
}

if ([string]::IsNullOrWhiteSpace($Command)) {
    Write-Error "No -Command supplied. This wrapper does not talk to Gmail itself; pass the agent/runner command that performs SEND/MONITOR/DETECT/REPLY/FOLLOW UP and updates progress.md."
    exit 1
}

if (-not (Test-Path $GoalFile)) {
    Write-Error "Goal file not found: $GoalFile"
    exit 1
}

if (-not (Test-Path $ProgressFile)) {
    Write-Error "Progress file not found: $ProgressFile"
    exit 1
}

$TerminalStates = @("resolved", "max_attempts_reached")
$iteration = 0

Write-Host "goal-loop.ps1 starting."
Write-Host "  GoalFile:            $GoalFile"
Write-Host "  ProgressFile:        $ProgressFile"
Write-Host "  IntervalSeconds:     $IntervalSeconds"
Write-Host "  MaxFollowUpAttempts: $MaxFollowUpAttempts"
Write-Host "  StopFile:            $StopFile"

while ($true) {
    if (Test-Path $StopFile) {
        Write-Host "Stop file found ($StopFile). Exiting."
        Write-HistoryEntry -Iteration $iteration -WrapperState "stopped" -Notes "stop file detected"
        break
    }

    $status = Get-ProgressField -FieldName "status"
    $resolution = Get-ProgressField -FieldName "resolution"
    $attemptCountRaw = Get-ProgressField -FieldName "attempt_count"
    $attemptCount = 0
    if ($attemptCountRaw -and [int]::TryParse($attemptCountRaw, [ref]$attemptCount)) {
        # parsed into $attemptCount
    }

    if (($status -and $TerminalStates -contains $status) -or ($resolution -and $TerminalStates -contains $resolution)) {
        Write-Host "Terminal state detected (status=$status, resolution=$resolution). Exiting without further action."
        Write-HistoryEntry -Iteration $iteration -WrapperState "stopped" -Notes "terminal state already recorded in progress.md"
        break
    }

    if ($attemptCount -ge $MaxFollowUpAttempts) {
        Write-Host "Maximum follow-up attempts reached ($attemptCount/$MaxFollowUpAttempts). Exiting without invoking the agent command."
        Write-HistoryEntry -Iteration $iteration -WrapperState "max_attempts_reached" -Notes "attempt_count $attemptCount >= MaxFollowUpAttempts $MaxFollowUpAttempts; agent command not invoked this iteration"
        break
    }

    if ($MaxIterations -gt 0 -and $iteration -ge $MaxIterations) {
        Write-Host "Reached MaxIterations ($MaxIterations). Exiting."
        Write-HistoryEntry -Iteration $iteration -WrapperState "stopped" -Notes "max iterations reached"
        break
    }

    $iteration++
    Write-Host "[$((Get-Date).ToString('HH:mm:ss'))] Iteration $iteration -> $Command"

    try {
        Invoke-Expression $Command
        Write-HistoryEntry -Iteration $iteration -WrapperState "ran" -Notes "agent command executed; see status/attempt_count/thread_id/resolution fields above for actual outcome"
    }
    catch {
        Write-HistoryEntry -Iteration $iteration -WrapperState "error" -Notes ($_.Exception.Message -replace '"', "'")
        Write-Warning "Iteration $iteration failed: $($_.Exception.Message)"
    }

    Start-Sleep -Seconds $IntervalSeconds
}
