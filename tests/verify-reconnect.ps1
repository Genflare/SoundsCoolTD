param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [ValidateSet('automatic','restart')][string]$Scenario='restart',
    [int]$Port=7502
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$engine = (Resolve-Path -LiteralPath $Godot).Path
$logs = Join-Path $project "build/reconnect-$Scenario-$Port"
New-Item -ItemType Directory -Path $logs -Force | Out-Null
$processes = @()

function Start-CoopPeer([string]$Role, [string]$profile) {
    $env:APPDATA = Join-Path $logs $profile
    New-Item -ItemType Directory -Path $env:APPDATA -Force | Out-Null
    $log = Join-Path $logs "$Role.log"
    $args = "--headless --path . --script res://tests/reconnect.gd --log-file `"$log`" -- --smoke $Role $Scenario $Port"
    Start-Process -FilePath $engine -WorkingDirectory $project -ArgumentList $args -PassThru -WindowStyle Hidden
}

try {
    $hostPeer = Start-CoopPeer 'host' 'host'
    $processes += $hostPeer
    Start-Sleep -Milliseconds 500
    $original = Start-CoopPeer 'original' 'guest'
    $processes += $original
    if ($Scenario -eq 'restart') {
        if (!$original.WaitForExit(16000) -or $original.ExitCode -ne 0) {
            throw 'Initial guest could not save its reconnect ticket.'
        }
        $processes += Start-CoopPeer 'intruder' 'intruder'
        Start-Sleep -Milliseconds 850
        $processes += Start-CoopPeer 'resume' 'guest'
    }
    foreach ($peer in $processes) {
        if (!$peer.WaitForExit(35000) -or $peer.ExitCode -ne 0) {
            throw "Peer $($peer.Id) did not finish the reconnect check successfully."
        }
    }
} finally {
    Get-ChildItem -LiteralPath $logs -Filter '*.log' | ForEach-Object {
        Write-Output $_.Name
        Get-Content -LiteralPath $_.FullName | Select-Object -Last 12
    }
    foreach ($peer in $processes) {
        if (!$peer.HasExited) { Stop-Process -Id $peer.Id }
    }
}
