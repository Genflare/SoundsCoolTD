param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [ValidateSet('full','extended','extended_object','chain','local','classic','mismatch','basic_classic_easy','basic_classic_normal','basic_extended_easy','basic_extended_normal')][string]$Scenario = 'full',
    [ValidateRange(2,8)][int]$Players = 8,
    [ValidateRange(1024,65535)][int]$Port = 7260,
    [ValidatePattern('^[a-z0-9_]+(,[a-z0-9_]+)*$')][string]$Builders
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$engine = (Resolve-Path -LiteralPath $Godot).Path
$logRoot = Join-Path $project "build/smoke-$Scenario-$Players-$Port"
New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
$peers = [ordered]@{}

function Start-Peer([string]$Role, [int]$Seat) {
    $name = "$Role-$Seat"
    $log = Join-Path $logRoot "$name.log"
    $env:APPDATA = Join-Path $logRoot "$name-userdata"
    New-Item -ItemType Directory -Path $env:APPDATA -Force | Out-Null
    $args = "--headless --max-fps 60 --path . --script res://tests/smoke.gd --log-file `"$log`" -- --smoke $Role $Scenario $Players $Port $Seat"
    if ($Builders) { $args += " $Builders" }
    $process = Start-Process -FilePath $engine -WorkingDirectory $project -ArgumentList $args -PassThru -WindowStyle Hidden
    $peers[$name] = @{ Process = $process; Log = $log }
}

try {
    if ($Scenario -in @('local','classic')) {
        Start-Peer local 0
    } else {
        Start-Peer host 0
        Start-Sleep -Milliseconds 550
        if ($Scenario -eq 'mismatch') {
            Start-Peer mismatch 1
        } else {
            for ($seat = 1; $seat -lt $Players; $seat++) {
                $role = if ($Scenario -eq 'chain' -and $Players -ge 3 -and $seat -eq $Players - 1) { 'drop' } else { 'guest' }
                Start-Peer $role $seat
                Start-Sleep -Milliseconds 170
            }
            if ($Players -eq 8 -and $Scenario -notlike 'basic_*') {
                Start-Sleep -Milliseconds 1200
                Start-Peer overflow 8
            }
        }
    }
    $deadline = [DateTime]::UtcNow.AddSeconds(290)
    $failed = $false
    $complete = $false
    while (!$complete -and [DateTime]::UtcNow -lt $deadline) {
        $complete = $true
        foreach ($peer in $peers.Values) {
            $peer.Process.Refresh()
            if ($Scenario -eq 'mismatch' -and $peer -eq $peers['host-0']) { continue }
            if (!$peer.Process.HasExited) {
                $complete = $false
            } elseif ($peer.Process.ExitCode -ne 0) {
                $failed = $true
            }
        }
        if ($failed -or $complete) { break }
        Start-Sleep -Milliseconds 300
    }
    foreach ($name in $peers.Keys) {
        $peer = $peers[$name]
        Write-Output ("{0} {1}" -f $name, $peer.Process.ExitCode)
        if (Test-Path -LiteralPath $peer.Log) {
            Select-String -LiteralPath $peer.Log -Pattern '^(RESULT|PASS|FAIL|SOLO|LOBBY_FULL|BASIC_COOP|SCRIPT ERROR|ERROR):? ' | ForEach-Object Line
        }
    }
    if (!$failed -and $complete -and $Scenario -like 'basic_*') {
        $hostResult = (Select-String -LiteralPath $peers['host-0'].Log -Pattern '^BASIC_COOP ').Line
        foreach ($peer in $peers.Values) {
            $peerResult = (Select-String -LiteralPath $peer.Log -Pattern '^BASIC_COOP ').Line
            if (!$hostResult -or $peerResult -cne $hostResult) {
                Write-Output "FAIL Co-op balance telemetry differs between peers"
                $failed = $true
                break
            }
        }
    }
    if ($failed -or !$complete) {
        exit 1
    }
} finally {
    foreach ($peer in $peers.Values) {
        if (!$peer.Process.HasExited) { Stop-Process -Id $peer.Process.Id }
    }
}
