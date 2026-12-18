# Windows PowerShell 5.1 or PowerShell 7. Never launches the resulting EXE.
[CmdletBinding()]
param(
    [string]$Fasm = 'C:\fasm\FASM.EXE',
    [string]$Reference = (Join-Path $PSScriptRoot 'EvilFoxNative.exe')
)
$ErrorActionPreference = 'Stop'
$Fasm = (Resolve-Path -LiteralPath $Fasm).Path
$expected = '44CAF607181AC5A2A9B387395A47F5796DF524505A5E284B7F760827222DE15D'
if ((Get-FileHash -LiteralPath $Reference -Algorithm SHA256).Hash -ne $expected) {
    throw 'Reference SHA-256 differs from the reference build target. See AUDIT.md.'
}
$target = [IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Reference).Path)
$build = Join-Path $PSScriptRoot ('build-' + [guid]::NewGuid().ToString('N') + '.exe')
$previous = $env:INCLUDE
Push-Location -LiteralPath $PSScriptRoot
try {
    $env:INCLUDE = Join-Path (Split-Path -Parent $Fasm) 'INCLUDE'
    & $Fasm 'main.asm' $build
    if ($LASTEXITCODE -ne 0) { throw 'FASM failed.' }
} finally {
    $env:INCLUDE = $previous
    Pop-Location
}
Write-Output "Independent build: $build"
$actual = [IO.File]::ReadAllBytes($build)
if ($actual.Length -ne $target.Length) { throw 'Executable size mismatch.' }
# These offsets are specific to the pinned 3.0.0 BETA binary.
foreach ($bytes in @($actual,$target)) {
    $stamp = [BitConverter]::ToUInt32($bytes,136)
    foreach ($offset in 136,320516,320564,320588,321080,321104,321128,321152,326464,326488) {
        if ([BitConverter]::ToUInt32($bytes,$offset) -ne $stamp) {
            throw "Unexpected PE timestamp at $offset."
        }
        [Array]::Clear($bytes,$offset,4)
    }
    [Array]::Clear($bytes,216,4) # PE OptionalHeader.CheckSum
}
for ($i=0; $i -lt $actual.Length; $i++) {
    if ($actual[$i] -ne $target[$i]) { throw "Byte mismatch at file offset $i." }
}
Write-Output 'PASS: bytes match except PE timestamps and PE checksum.'
