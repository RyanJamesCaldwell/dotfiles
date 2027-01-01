param(
  [Parameter(Mandatory)]
  [string] $Destination,
  [string] $ExpectedOrigin
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') {
  throw 'Run this script in native Windows PowerShell, not WSL.'
}

$source = Join-Path $Destination '.local\share\agent-skills'
$skills = Join-Path $Destination '.agents\skills'

function Invoke-SkillsGit {
  & git @args
  if ($LASTEXITCODE -ne 0) {
    throw "Private skills Git command failed: $($args -join ' ')"
  }
}

if ($PSBoundParameters.ContainsKey('ExpectedOrigin')) {
  if (-not $ExpectedOrigin) {
    throw 'The private skills checkout URL is missing from the external configuration.'
  }
  try {
    $checkout = Get-Item -LiteralPath $source -Force -ErrorAction Stop
  } catch [System.Management.Automation.ItemNotFoundException] {
    return
  }

  if (-not $checkout.PSIsContainer -or ($checkout.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw "Private skills source is not a regular checkout: $source"
  }
  $worktree = Invoke-SkillsGit -C $source rev-parse --show-toplevel
  $origins = @($ExpectedOrigin, ($ExpectedOrigin -creplace '^https://([^/]+)/', 'git@$1:'))
  if ([IO.Path]::GetFullPath($worktree) -ne $checkout.FullName -or
      (Invoke-SkillsGit -C $source remote get-url origin) -cnotin $origins) {
    throw "Private skills source is not the expected checkout: $source"
  }
  if (Invoke-SkillsGit -C $source status --porcelain --untracked-files=all --ignored) {
    throw "Private skills source has local changes; preserve them before syncing: $source"
  }
  Invoke-SkillsGit -C $source merge-base --is-ancestor HEAD refs/remotes/origin/main
  return
}

$targets = @(Get-ChildItem -LiteralPath (Join-Path $source 'skills') -Directory |
  Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md') -PathType Leaf })
if ($targets.Count -eq 0) {
  throw "No installable skills found in $source"
}

[IO.Directory]::CreateDirectory($skills) | Out-Null
$existing = @{}
Get-ChildItem -LiteralPath $skills -Force | ForEach-Object { $existing[$_.Name] = $_ }
foreach ($target in $targets) {
  $link = Join-Path $skills $target.Name
  $item = $existing[$target.Name]
  if ($null -ne $item) {
    if ($item.LinkType -ne 'Junction' -or [string]$item.Target -ne $target.FullName) {
      Write-Warning "Keeping existing skill at $link"
    }
    continue
  }
  New-Item -ItemType Junction -Path $link -Target $target.FullName | Out-Null
  Write-Output "Linked $link"
}
