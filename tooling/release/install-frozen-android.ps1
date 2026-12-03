param([string]$Serial,[switch]$ValidateOnly)
$ErrorActionPreference='Stop'
$delivery='D:\PlaySpotReleaseDelivery\20261102\final-local-rc-fbd5b271'
$apk=Join-Path $delivery 'PlaySpot-1.0.0+1-fbd5b271-LOCAL-ONLY.apk'
$expected='0b5694b76ba621dcd1bc3c8bd310ba5397889eb1ae9cbf8d2bff8e767c2b0177'
if((Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected){throw 'Frozen APK hash mismatch.'}
& (Join-Path $PSScriptRoot 'launch-frozen-rc.ps1') -ValidateOnly
$localStatus=Get-Content -LiteralPath '\\wsl.localhost\PlaySpotAcceptance20261030\opt\playspot-dev-clean-20261031\private\status.json' -Raw | ConvertFrom-Json
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip=[IO.Compression.ZipFile]::OpenRead($apk)
try{
 $entry=$zip.GetEntry('lib/arm64-v8a/libapp.so')
 $stream=$entry.Open();$memory=[IO.MemoryStream]::new()
 try{$stream.CopyTo($memory);$compiled=[Text.Encoding]::ASCII.GetString($memory.ToArray())}finally{$stream.Dispose();$memory.Dispose()}
 if(-not $compiled.Contains($localStatus.ANON_KEY)){throw 'Frozen APK public key differs from selected local backend; do not replace credentials.'}
}finally{$zip.Dispose()}
$adb='D:\Android\Sdk\platform-tools\adb.exe'
if(-not(Test-Path -LiteralPath $adb)){throw 'Android platform-tools missing; do not download or change SDK automatically.'}
if($ValidateOnly){Write-Output 'APK/backend validation passed. No device connection, reverse, install or app launch performed.';return}
if([string]::IsNullOrWhiteSpace($Serial) -or $Serial -notmatch '^[A-Za-z0-9_.:-]+$'){throw 'Pass -Serial with the explicitly selected authorized device from adb devices.'}
$deviceState=& $adb -s $Serial get-state 2>$null
if($LASTEXITCODE -ne 0 -or $deviceState.Trim() -ne 'device'){throw 'Selected Android device is not connected and authorized. Approve USB debugging on that device first.'}
$mappings=@(& $adb -s $Serial reverse --list)
if($LASTEXITCODE -ne 0){throw 'Cannot inspect selected-device reverse mappings.'}
foreach($mapping in $mappings){
 if($mapping -match '\stcp:56821\s+(\S+)' -and $Matches[1] -ne 'tcp:56821'){
  throw 'Existing device port56821 mapping differs; preserve it and resolve manually.'
 }
}
& $adb -s $Serial reverse tcp:56821 tcp:56821
if($LASTEXITCODE -ne 0){throw 'USB loopback forwarding failed. Android localhost is not the Windows host without forwarding.'}
& $adb -s $Serial install -r $apk
if($LASTEXITCODE -ne 0){throw 'APK installation failed. Do not uninstall, clear data, downgrade or substitute signing keys.'}
$component=@(& $adb -s $Serial shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER com.playspot.client.local | Where-Object {$_ -match '^com\.playspot\.client\.local/[A-Za-z0-9._]+$'})
if($component.Count -ne 1){throw 'Cannot uniquely resolve the installed local app launcher.'}
& $adb -s $Serial shell am start -n $component[0]
if($LASTEXITCODE -ne 0){throw 'Local app launch failed.'}
Write-Output 'Local-only app installed/launched. Keep USB connected. Reapply reverse after reconnect/restart; no public artifact or Play upload.'
