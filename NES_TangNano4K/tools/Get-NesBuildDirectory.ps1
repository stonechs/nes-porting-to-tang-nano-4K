# Return the absolute output directory for this checkout, independent of the caller's cwd.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$version = (Get-Content -LiteralPath (Join-Path $root 'VERSION') -Raw -Encoding UTF8).Trim()
if ($version -cnotmatch '^V[0-9]+(\.[0-9]+){1,2}$') {
    throw "Invalid NES version in $root\VERSION"
}
Join-Path $root "build/$version"
