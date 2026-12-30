# SPDX-License-Identifier: GPL-3.0-or-later
# Windows PowerShell 5.1+ and Visual Studio 2022 Build Tools with x86 C++.
param([string]$OutDir, [string]$Windower)
$ErrorActionPreference='Stop'
if (!$OutDir) { $OutDir=Join-Path $env:TEMP ('BattleDim-build-'+[guid]::NewGuid().ToString('N')) }
$vs=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC'
$sdk=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Windows Kits\10'
$vc=(Get-ChildItem -LiteralPath $vs -Directory | Sort-Object {[version]$_.Name} -Descending | Select-Object -First 1).FullName
$ver=(Get-ChildItem -LiteralPath "$sdk\Include" -Directory | Where-Object {Test-Path -LiteralPath (Join-Path $_.FullName 'um\Windows.h')} | Sort-Object {[version]$_.Name} -Descending | Select-Object -First 1).Name
$tools=Join-Path $vc 'bin\Hostx64\x86'
$oldPath=$env:PATH
$oldInclude=$env:INCLUDE
$oldLib=$env:LIB
function Invoke-Builder ([string]$tool,[string[]]$parameters) {
    & (Join-Path $tools "$tool.exe") @parameters
    if ($LASTEXITCODE -ne 0) {throw "$tool error $LASTEXITCODE"}
}
function Invoke-OfflineTest ([string]$exe,[string[]]$arguments) {
    & $exe @arguments
    if ($LASTEXITCODE -ne 0) {throw "Test $exe error $LASTEXITCODE"}
}
if(!(Test-Path -LiteralPath $OutDir)) {New-Item -ItemType Directory -Path $OutDir|Out-Null}
$OutDir=(Resolve-Path -LiteralPath $OutDir).Path
Push-Location -LiteralPath $PSScriptRoot
try {
    $env:PATH="$tools;$oldPath"
    $env:INCLUDE="$vc\include;$sdk\Include\$ver\ucrt;$sdk\Include\$ver\um;$sdk\Include\$ver\shared"
    $env:LIB="$vc\lib\x86;$sdk\Lib\$ver\ucrt\x86;$sdk\Lib\$ver\um\x86"
    $common=@('/nologo','/W4','/WX','/std:c++17','/O2','/MT','/EHsc','/utf-8','/permissive-')
    $import="$OutDir\LuaCore.lib"
    Invoke-Builder lib @('/nologo','/machine:x86','/def:src\LuaCore.def',"/out:$import")
    Invoke-Builder cl ($common+@('tests\native.cpp',"/Fo$OutDir\native.obj","/Fe$OutDir\native.exe"))
    Invoke-OfflineTest "$OutDir\native.exe" @()
    Invoke-Builder cl ($common+@('/LD','src\module.cpp',"/Fo$OutDir\module.obj","/Fe$OutDir\_battledim041.dll",$import,'user32.lib','/link','/DEF:src\battle.def',"/IMPLIB:$OutDir\_battledim041.lib",'/DYNAMICBASE','/NXCOMPAT'))
    if ($Windower) {
        $core=Join-Path $Windower 'plugins\LuaCore.dll'
        if(!(Test-Path -LiteralPath $core)){throw 'Missing Windower LuaCore.dll'}
        $testDir=Join-Path $OutDir ('offline-'+[guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $testDir | Out-Null
        New-Item -ItemType Directory -Path "$testDir\libs" | Out-Null
        Copy-Item -LiteralPath "$OutDir\_battledim041.dll" -Destination "$testDir\libs"
        if (Test-Path -LiteralPath '.\BattleDim.lua'){ Copy-Item -LiteralPath '.\BattleDim.lua' -Destination $testDir }
        Invoke-Builder cl ($common+@('tests\host.cpp',"/Fo$OutDir\host.obj","/Fe$testDir\test-host.exe",$import))
        $env:PATH=(Split-Path -LiteralPath $core)+';'+$env:PATH
        Push-Location -LiteralPath $testDir
        try {
            New-Item -ItemType Directory -Path (Join-Path $testDir 'data') | Out-Null
            foreach($test in @('abi','lifecycle')) {
                $script=Join-Path $PSScriptRoot "tests\$test.lua"
                if(Test-Path -LiteralPath $script){Invoke-OfflineTest "$testDir\test-host.exe" @($script)}
            }
            $prevMasks=$env:BD_MIXED_MASKS
            try {
                foreach($cohort in '0','1') {
                    $env:BD_MIXED_MASKS=$cohort
                    Write-Host "Mixed preset cohort=$cohort"
                    & (Join-Path $PSScriptRoot 'tests\Run-Multi.ps1') -HostPath "$testDir\test-host.exe" -TestDir $testDir
                }
            } finally { $env:BD_MIXED_MASKS=$prevMasks }
        } finally { Pop-Location }
    }
    Write-Host "Built $OutDir\_battledim041.dll. Nothing installed."
} finally { $env:PATH=$oldPath; $env:INCLUDE=$oldInclude; $env:LIB=$oldLib; Pop-Location }
