# SPDX-License-Identifier: GPL-3.0-or-later
# Run from Build.ps1 with the x86 LuaCore directory on PATH.
param(
    [Parameter(Mandatory=$true)][string]$HostPath,
    [Parameter(Mandatory=$true)][string]$TestDir
)
$ErrorActionPreference='Stop'
$HostPath=(Resolve-Path -LiteralPath $HostPath).Path
$TestDir=(Resolve-Path -LiteralPath $TestDir).Path
if ($HostPath -ne (Join-Path $TestDir 'test-host.exe')) {throw 'Expected the offline test-host.exe in TestDir'}
$run=Join-Path $TestDir ('multi-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
New-Item -ItemType Directory -Path "$run\data" | Out-Null
[IO.File]::WriteAllText("$run\data\autostart.txt","auto")
Copy-Item -LiteralPath "$TestDir\BattleDim.lua","$PSScriptRoot\multi.lua" -Destination $run
Write-Host "12-worker sandbox: $run"

Copy-Item -LiteralPath "$TestDir\libs" -Destination "$run\libs" -Recurse
$workers=@()
$timer=[Diagnostics.Stopwatch]::StartNew()
try {
    foreach ($slot in 1..12) {
        $start=[Diagnostics.ProcessStartInfo]::new()
        $start.FileName=$HostPath
        $start.Arguments='multi.lua'
        $start.WorkingDirectory=$run
        $start.UseShellExecute=$false
        $start.CreateNoWindow=$true
        $start.WindowStyle=[Diagnostics.ProcessWindowStyle]::Hidden
        $start.RedirectStandardOutput=$true
        $start.RedirectStandardError=$true
        $start.EnvironmentVariables['BD_SLOT']=[string]$slot
        $p=[Diagnostics.Process]::Start($start)
        $entry=[pscustomobject]@{Slot=$slot; Process=$p; Out=$null; Err=$null; Done=$false}
        $workers+=$entry
        $entry.Out=$p.StandardOutput.ReadToEndAsync()
        $entry.Err=$p.StandardError.ReadToEndAsync()
    }
    $released=$false
    $remaining=12
    while ($remaining -gt 0) {
        $ready=0
        foreach ($w in $workers) {
            if ($w.Done) {continue}
            if ($w.Process.HasExited) {
                if (!$w.Out.Wait(2000) -or !$w.Err.Wait(2000)) {throw "Output timeout for slot $($w.Slot)"}
                $out=$w.Out.Result.Trim()
                $err=$w.Err.Result.Trim()
                $code=$w.Process.ExitCode
                if (!$released -or $code -ne 0 -or !$out.Contains("PASS multi slot=$($w.Slot) ")) {
                    throw "Worker $($w.Slot) failed (exit $code) $err $out"
                }
                Write-Host $out
                if ($err) {Write-Warning $err}
                $w.Done=$true
                $remaining--
            } elseif (!$released -and [IO.File]::Exists("$run\ready-$($w.Slot).txt")) {
                $ready++
            }
        }
        if (!$released -and $ready -eq 12) {
            [IO.File]::WriteAllText("$run\go.txt",'go')
            $released=$true
            $timer.Restart()
        }
        if ($timer.Elapsed.TotalSeconds -gt 40) {throw "Worker timeout (released=$released, remaining=$remaining)"}
        if ($remaining) {Start-Sleep -Milliseconds 25}
    }
} finally {
    foreach ($w in $workers) {
        try {
            if (!$w.Process.HasExited) {
                $w.Process.Kill()
                if (!$w.Process.WaitForExit(3000)) {Write-Warning "Worker $($w.Slot) did not stop"}
            }
        } catch {Write-Warning "Worker $($w.Slot) cleanup: $_"}
        finally {$w.Process.Dispose()}
    }
}
