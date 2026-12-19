$ErrorActionPreference = 'Stop'
$toolsDir = "$(Split-Path -parent $MyInvocation.MyCommand.Definition)"
$url = 'https://github.com/gncnpk/nemesiis-honeypot/releases/download/v1.0.3/iis-honeypot-windows.zip'
$checksum = 'beb20e6fcdf65f34d12c8b6c0fdfdd17fb509e3df241b4f71e1d6a2a6460f085'
$packageArgs = @{
  packageName   = $env:ChocolateyPackageName
  unzipLocation = $toolsDir
  url           = $url
  checksum      = $checksum
  checksumType  = 'sha256'
}
Install-ChocolateyZipPackage @packageArgs
$exe = Join-Path $toolsDir 'iis-honeypot.exe'
Install-BinFile -Name 'iis-honeypot' -Path $exe
Write-Host 'Run: iis-honeypot --port 8081'
Write-Host 'Set log_path in your config to a writable Windows path. Reporting is off by default.'
