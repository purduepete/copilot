<#
Saves the Pushover keys that Send-Pushover.ps1 uses, encrypted for the current Windows account.

Run it in your own PowerShell window: it prompts for both keys without showing them, checks them
with Pushover, then saves them. A rejected key leaves the existing file unchanged.

Windows ties the file to one account on one PC. Run this again on a new PC, or if Windows signs you
in under a different account ID.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$user = Read-Host 'Pushover user key' -AsSecureString
$token = Read-Host 'Pushover application token' -AsSecureString

$check = Invoke-RestMethod -Method Post -Uri 'https://api.pushover.net/1/users/validate.json' -TimeoutSec 20 -SkipHttpErrorCheck -Body @{
    user  = [System.Net.NetworkCredential]::new('', $user).Password
    token = [System.Net.NetworkCredential]::new('', $token).Password
}
if ($check.status -ne 1) { throw "Pushover rejected the keys, so nothing was saved: $($check.errors -join '; ')" }

$path = Join-Path $env:LOCALAPPDATA 'Copilot\pushover.credential.xml'
[IO.Directory]::CreateDirectory((Split-Path $path)) | Out-Null
$partial = "$path.new"
[pscustomobject]@{ user = $user; token = $token } | Export-Clixml -LiteralPath $partial -Force
Move-Item -LiteralPath $partial -Destination $path -Force
Write-Host "Saved $path"

& (Join-Path $PSScriptRoot 'Send-Pushover.ps1') -Force -Title 'Pushover is working' -Message "Notifications from $env:COMPUTERNAME are set up." -MarkerPath (Join-Path $env:TEMP 'pushover-setup-no-marker.txt')
