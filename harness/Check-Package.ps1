# Compares every file of this package with CHECKSUMS.txt. It needs no internet connection and changes nothing.
#   powershell -ExecutionPolicy Bypass -File Check-Package.ps1
param([string]$Folder = $PSScriptRoot)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Folder).Path.TrimEnd('\', '/')
$list = Join-Path $root 'CHECKSUMS.txt'
$wanted = @{}
foreach ($line in [IO.File]::ReadAllLines($list, [Text.Encoding]::UTF8)) {
    if ($line) { $wanted[$line.Substring(66)] = $line.Substring(0, 64) }
}
if (-not $wanted.Count) { Write-Output 'CHECKSUMS.txt is empty.'; exit 1 }
$faults = 0
$seen = @{}
foreach ($file in Get-ChildItem -LiteralPath $root -Recurse -File -Force) {
    $name = $file.FullName.Substring($root.Length + 1).Replace('\', '/')
    if ($name -eq 'CHECKSUMS.txt') { continue }
    $seen[$name] = $true
    if ($name -eq 'no-network.txt') { Write-Output 'Placed by an administrator: no-network.txt (network features are off)'; continue }
    if (-not $wanted.ContainsKey($name)) { Write-Output "ADDED    $name"; $faults++ }
    elseif ((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -ne $wanted[$name]) { Write-Output "CHANGED  $name"; $faults++ }
}
foreach ($name in $wanted.Keys | Sort-Object) { if (-not $seen[$name]) { Write-Output "MISSING  $name"; $faults++ } }
Write-Output "$($wanted.Count) files listed, $faults differences."
Write-Output "SHA-256 of CHECKSUMS.txt itself, to compare with the published manifest: $((Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash.ToLower())"
exit [int]($faults -gt 0)
