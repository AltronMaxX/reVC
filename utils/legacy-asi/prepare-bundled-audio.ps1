#Requires -Version 5.1
[CmdletBinding()]
param(
    # Validate what the linker actually recorded, without running the PE.
    [string]$VerifyCore
)

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$output = Join-Path $root 'build/legacy-asi-bundled/bundled-audio'
$specs = @(
    @{ Source = 'vendor/openal-soft/dist/Win32/OpenAL32.dll'; Alias = 'OpenAL32-x86.dll'; Library = 'OpenAL32.lib' }
    @{ Source = 'vendor/mpg123/dist/Win32/libmpg123-0.dll'; Alias = 'libmpg123-0-x86.dll'; Library = 'libmpg123-0.lib' }
    @{ Source = 'vendor/libsndfile/dist/Win32/libsndfile-1.dll'; Alias = 'libsndfile-1-x86.dll'; Library = 'libsndfile-1.lib' }
)

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
$librarians = & $vswhere -latest -version '[17.0,18.0)' -products '*' `
    -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -find 'VC\Tools\MSVC\**\bin\Hostx64\x86\lib.exe'
if ($LASTEXITCODE -ne 0 -or !$librarians) { throw 'MSVC 2022 x86 librarian not found.' }
$librarian = $librarians | Select-Object -First 1
$dumpbin = Join-Path ([IO.Path]::GetDirectoryName($librarian)) 'dumpbin.exe'

function Assert-X86Dll([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    $reader = [IO.BinaryReader]::new($stream)
    try {
        if ($stream.Length -lt 64 -or $reader.ReadUInt16() -ne 0x5A4D) {
            throw "Not a PE file: $Path"
        }
        $stream.Position = 0x3C
        $pe = $reader.ReadUInt32()
        if ($pe -lt 64 -or $pe -gt ($stream.Length - 26)) {
            throw "Invalid PE offset: $Path"
        }
        $stream.Position = $pe
        if ($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne 0x014C) {
            throw "Not an x86 PE file: $Path"
        }
        $stream.Position = $pe + 22
        if (!($reader.ReadUInt16() -band 0x2000) -or $reader.ReadUInt16() -ne 0x010b) {
            throw "Not a Win32 DLL: $Path"
        }
    } finally { $reader.Dispose() }
}

if ($VerifyCore) {
    $core = (Resolve-Path -LiteralPath $VerifyCore).Path
    Assert-X86Dll $core
    $dependencies = & $dumpbin /nologo /dependents $core
    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect reVC-core.dll dependencies: $core" }
    $names = @($dependencies | ForEach-Object {
        if ($_.Trim() -match '^[a-zA-Z0-9._-]+\.dll$') { $_.Trim() }
    })
    foreach ($spec in $specs) {
        $original = [IO.Path]::GetFileName($spec.Source)
        if ($original -in $names) { throw "Bundled legacy core still imports $original." }
    }
    foreach ($required in 'OpenAL32-x86.dll', 'libmpg123-0-x86.dll') {
        if ($required -notin $names) { throw "Bundled legacy core does not import $required." }
    }
    Write-Output 'Verified the bundled legacy audio imports.'
    return
}

$libDirectory = Join-Path $output 'lib'
$dllDirectory = Join-Path $output 'bin'
New-Item -ItemType Directory -Path $libDirectory,$dllDirectory -Force | Out-Null
foreach ($spec in $specs) {
    $source = Join-Path $root $spec.Source
    Assert-X86Dll $source
    $exports = & $dumpbin /nologo /exports $source
    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect audio DLL exports: $source" }
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $exportCount = 0
    $entries = @(foreach ($line in $exports) {
        if ($line -match '^\s*(\d+) number of names\s*$') {
            $exportCount = [int]$Matches[1]
        } elseif ($line -cmatch '^\s*(\d+)\s+[0-9A-Fa-f]+\s+[0-9A-Fa-f]{8}\s+([A-Za-z_][A-Za-z0-9_]*)\s*$') {
            $ordinal, $name = $Matches[1], $Matches[2]
            if (!$names.Add($name)) { throw "Duplicate audio export in ${source}: $name" }
            "    $name @$ordinal"
        }
    })
    if ($exportCount -eq 0 -or $entries.Count -ne $exportCount) {
        throw "Unexpected export format in $source. The bundled audio DLLs use named C functions."
    }
    # The .lib basename is unchanged so existing MSVC pragma directives work;
    # the module imported from it is distinct from the 64-bit DLL in the root.
    $definition = Join-Path $libDirectory ([IO.Path]::ChangeExtension($spec.Library, '.def'))
    $library = Join-Path $libDirectory $spec.Library
    $lines = @("LIBRARY $($spec.Alias)", 'EXPORTS') + $entries
    [IO.File]::WriteAllLines($definition, [string[]]$lines, [Text.Encoding]::ASCII)
    & $librarian /nologo /machine:x86 "/def:$definition" "/out:$library"
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $library -PathType Leaf)) {
        throw "Failed to make an x86 import library for $($spec.Alias)."
    }
    Copy-Item -LiteralPath $source -Destination (Join-Path $dllDirectory $spec.Alias) -Force
    Write-Output "Prepared $($spec.Alias) ($exportCount imports)"
}
