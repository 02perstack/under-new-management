[CmdletBinding()]
param(
    [string]$Godot = 'godot',
    [Parameter(Mandatory)][string]$Destination
)

$ErrorActionPreference = 'Stop'
$destinationPath = [IO.Path]::GetFullPath($Destination)
$projectPath = [IO.Path]::GetFullPath($PSScriptRoot)
if ($destinationPath.TrimEnd([IO.Path]::DirectorySeparatorChar) -eq $projectPath -or
    $destinationPath.StartsWith($projectPath + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Choose a destination outside the Godot project folder.'
}

New-Item -ItemType Directory -Path $destinationPath -Force | Out-Null
$executable = Join-Path $destinationPath 'UnderNewManagement.exe'
# Stale outputs from an earlier export must not pass the checks below.
Remove-Item -LiteralPath $executable, (Join-Path $destinationPath 'UnderNewManagement.pck') -ErrorAction SilentlyContinue
& $Godot --headless --path $projectPath --export-release 'Windows Desktop' $executable
if ($LASTEXITCODE -ne 0) {
    throw 'Windows export failed. Use the Godot console executable and install its matching export templates.'
}
if (-not (Test-Path -LiteralPath $executable -PathType Leaf) -or
    -not (Test-Path -LiteralPath (Join-Path $destinationPath 'UnderNewManagement.pck') -PathType Leaf)) {
    throw 'Windows export did not produce both the executable and resource pack.'
}
