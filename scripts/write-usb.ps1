# Write a Linux ISO raw to a USB stick from Windows, with safety checks.
# Run from an elevated PowerShell:
#   .\write-usb.ps1 -Iso .\debian-13.x.x-amd64-netinst.iso -DiskName "SMI USB DISK" -MinGB 25 -MaxGB 33
# It refuses to run unless exactly ONE disk matches: USB bus, the given name,
# a size inside the range, and not the boot/system disk.
param(
  [Parameter(Mandatory)] [string] $Iso,
  [Parameter(Mandatory)] [string] $DiskName,
  [int] $MinGB = 4,
  [int] $MaxGB = 128
)
$ErrorActionPreference = 'Stop'

$d = @(Get-Disk | Where-Object {
  $_.BusType -eq 'USB' -and $_.FriendlyName -eq $DiskName -and
  $_.Size -gt ($MinGB * 1GB) -and $_.Size -lt ($MaxGB * 1GB) -and
  -not $_.IsBoot -and -not $_.IsSystem })
if ($d.Count -ne 1) { throw "Expected exactly one matching USB disk, found $($d.Count). Nothing was written." }
$n = $d[0].Number
Write-Host ("Target: disk {0} - {1} - {2:N1} GB" -f $n, $d[0].FriendlyName, ($d[0].Size / 1GB))

Clear-Disk -Number $n -RemoveData -RemoveOEM -Confirm:$false
Start-Sleep 2

$in  = [IO.File]::OpenRead((Resolve-Path $Iso))
$out = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite,
                                [IO.FileShare]::ReadWrite, 4MB, [IO.FileOptions]::WriteThrough)
$buf = New-Object byte[] (4MB); $total = 0
while (($r = $in.Read($buf, 0, $buf.Length)) -gt 0) {
  if ($r % 512) { $pad = $r + (512 - $r % 512); [Array]::Clear($buf, $r, $pad - $r); $r = $pad }  # whole sectors only
  $out.Write($buf, 0, $r); $total += $r
  Write-Progress -Activity "Writing" -Status ("{0} MB" -f [int]($total / 1MB)) -PercentComplete ([math]::Min(100, 100 * $total / $in.Length))
}
$out.Flush(); $out.Close(); $in.Close()
Write-Host "Written $total bytes."

# Verify the first 64 MB
$a = [IO.File]::OpenRead((Resolve-Path $Iso))
$b = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
$x = New-Object byte[] (64MB); $y = New-Object byte[] (64MB)
[void]$a.Read($x, 0, $x.Length); [void]$b.Read($y, 0, $y.Length); $a.Close(); $b.Close()
$sha = [Security.Cryptography.SHA256]::Create()
$ok = [BitConverter]::ToString($sha.ComputeHash($x)) -eq [BitConverter]::ToString($sha.ComputeHash($y))
Write-Host "Verify first 64 MB: $ok"
