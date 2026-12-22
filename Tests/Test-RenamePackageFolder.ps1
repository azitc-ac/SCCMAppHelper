<#
.SYNOPSIS
    Checks that Rename-PackageFolder renames a package folder all or nothing.

.DESCRIPTION
    Builds a throw-away package folder in %TEMP% with 20 files and holds one of
    them open the way a scanner or an editor does (read share, no delete share).
    The rename must then fail and leave every file under the old name - no half
    package under the new one. Without the lock the rename must move everything.

    The function is taken from Functions\functions.ps1 through the parser, so the
    test runs the code the tool runs, without loading the rest of the tool.

.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -File .\Tests\Test-RenamePackageFolder.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot '..\Functions\functions.ps1'
$ast = [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $source), [ref]$null, [ref]$null)
$fn = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Rename-PackageFolder' }, $true) | Select-Object -First 1
if (-not $fn) { Write-Host 'FAIL Rename-PackageFolder not found in functions.ps1'; exit 1 }
. ([scriptblock]::Create($fn.Extent.Text))

$failed = 0
function Report([bool]$Ok, [string]$Text) {
    if ($Ok) { Write-Host "OK   $Text" } else { Write-Host "FAIL $Text"; $script:failed++ }
}

$root = Join-Path $env:TEMP ('RenamePackageFolder-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root
try {
    $old = Join-Path $root 'MyApp 1.0'
    $null = New-Item -ItemType Directory -Path (Join-Path $old 'Files')
    1..20 | ForEach-Object { Set-Content -LiteralPath (Join-Path $old ('Files\f{0:D2}.txt' -f $_)) -Value $_ }
    $new = Join-Path $root 'MyApp - 1.0'

    # 1. one file open: nothing may move
    $lock = [System.IO.File]::Open((Join-Path $old 'Files\f10.txt'), 'Open', 'Read', 'Read')
    $threw = $false
    try { $null = Rename-PackageFolder -Path $old -NewName 'MyApp - 1.0' } catch { $threw = $true }
    finally { $lock.Dispose() }
    Report $threw 'open file: the rename fails'
    $left = @(Get-ChildItem -LiteralPath $old -Recurse -File -ErrorAction SilentlyContinue).Count
    $moved = @(Get-ChildItem -LiteralPath $new -Recurse -File -ErrorAction SilentlyContinue).Count
    Report ($left -eq 20 -and $moved -eq 0) "open file: all 20 files stay under the old name (old $left, new $moved)"
    if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Recurse -Force }

    # 2. nothing open: everything moves
    $result = Rename-PackageFolder -Path $old -NewName 'MyApp - 1.0'
    $moved = @(Get-ChildItem -LiteralPath $new -Recurse -File).Count
    Report ($result -eq $new -and $moved -eq 20 -and -not (Test-Path -LiteralPath $old)) "no lock: all 20 files under the new name ($moved)"

    # 3. the target exists: refused before anything happens
    $null = New-Item -ItemType Directory -Path $old
    $threw = $false
    try { $null = Rename-PackageFolder -Path $old -NewName 'MyApp - 1.0' } catch { $threw = $_.Exception.Message -like '*exists already*' }
    Report $threw 'existing target: refused with a message'
}
finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failed) { Write-Host "$failed check(s) failed"; exit 1 }
Write-Host 'all checks passed'
exit 0
