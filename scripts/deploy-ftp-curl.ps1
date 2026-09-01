param(
  [Parameter(Mandatory = $true)]
  [string]$Server,

  [Parameter(Mandatory = $true)]
  [string]$Username,

  [Parameter(Mandatory = $true)]
  [string]$PasswordFile,

  [Parameter(Mandatory = $true)]
  [string]$LocalRoot,

  [string]$RemoteRoot = "/"
)

$ErrorActionPreference = "Stop"

$resolvedLocalRoot = [System.IO.Path]::GetFullPath($LocalRoot)
if (-not (Test-Path -LiteralPath $resolvedLocalRoot -PathType Container)) {
  throw "Der lokale Veröffentlichungsordner wurde nicht gefunden."
}

$resolvedPasswordFile = [System.IO.Path]::GetFullPath($PasswordFile)
if (-not (Test-Path -LiteralPath $resolvedPasswordFile -PathType Leaf)) {
  throw "Die temporäre Zugangsdaten-Datei wurde nicht gefunden."
}

$password = [System.IO.File]::ReadAllText($resolvedPasswordFile).Trim()
$curl = (Get-Command curl.exe -ErrorAction Stop).Source
$uploaded = 0
$localRootPrefix = $resolvedLocalRoot.TrimEnd("\") + "\"

foreach ($file in Get-ChildItem -LiteralPath $resolvedLocalRoot -Recurse -File) {
  if (-not $file.FullName.StartsWith($localRootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Eine Datei liegt außerhalb des Veröffentlichungsordners."
  }

  $relativePath = $file.FullName.Substring($localRootPrefix.Length).Replace("\", "/")
  $encodedPath = ($relativePath.Split("/") | ForEach-Object { [System.Uri]::EscapeDataString($_) }) -join "/"
  $remotePath = $RemoteRoot.TrimEnd("/") + "/" + $encodedPath
  $uri = "ftp://$Server$remotePath"

  & $curl --silent --show-error --fail --retry 5 --retry-all-errors --retry-delay 1 --ftp-create-dirs --user "${Username}:$password" --upload-file $file.FullName $uri
  if ($LASTEXITCODE -ne 0) {
    throw "FTP-Upload fehlgeschlagen: $relativePath"
  }
  $uploaded++
}

[ordered]@{
  uploaded = $uploaded
  local_root = $resolvedLocalRoot
} | ConvertTo-Json -Compress
