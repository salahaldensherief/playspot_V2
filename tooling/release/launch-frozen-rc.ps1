param([switch]$ValidateOnly,[switch]$NoBrowser,[switch]$StopWeb)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$delivery='D:\PlaySpotReleaseDelivery\20261102\final-local-rc-fbd5b271'
$dashboard='D:\flutter_projects\play_spot_dashboard'
$private='\\wsl.localhost\PlaySpotAcceptance20261030\opt\playspot-dev-clean-20261031\private'
$server=Join-Path $root 'tooling/local-supabase/local-web-server.mjs'
$state=Join-Path $delivery 'frozen-web-processes.json'
if($StopWeb){
 $stopped=0
 if(Test-Path -LiteralPath $state){
  foreach($entry in @(Get-Content -LiteralPath $state -Raw | ConvertFrom-Json)){
   $process=Get-CimInstance Win32_Process -Filter "ProcessId=$($entry.id)" -ErrorAction SilentlyContinue
   $recordedTicks=if($entry.started -is [datetime]){$entry.started.ToUniversalTime().Ticks}else{[DateTimeOffset]::Parse([string]$entry.started).UtcDateTime.Ticks}
   if($process -and $process.CreationDate.ToUniversalTime().Ticks -eq $recordedTicks -and
    $process.CommandLine.Contains($server) -and $process.CommandLine.Contains($entry.webRoot)){
    Stop-Process -Id $entry.id -ErrorAction Stop
    $stopped++
   }
  }
 }
 Write-Output "Stopped $stopped matching recorded web processes. Backend and app data preserved."
 return
}
$registered=@(Get-ItemProperty HKCU:/Software/Microsoft/Windows/CurrentVersion/Lxss/* | Where-Object DistributionName -eq 'PlaySpotAcceptance20261030')
if($registered.Count -ne 1 -or $registered[0].BasePath.TrimEnd('\') -ne 'D:\PlaySpotIsolated20261030\wsl'){throw 'Dedicated backend storage identity differs; preserve it and stop.'}
$daemon=& wsl.exe -d PlaySpotAcceptance20261030 --exec env DOCKER_HOST=unix:///run/playspot-docker.sock docker info --format '{{.ID}}'
if($LASTEXITCODE -ne 0 -or $daemon -ne 'a5425fa1-5622-4997-8e86-a80a06cec53d'){throw 'Dedicated daemon unavailable/different. Restore only the documented owned runtime; no reset, initialization or Docker Desktop fallback.'}
& node.exe (Join-Path $PSScriptRoot 'verify-frozen-acceptance.mjs') --package $delivery --dashboard $dashboard --private $private
if($LASTEXITCODE -ne 0){throw 'Frozen RC/local backend verification failed. Do not substitute another backend or initialize/reset anything.'}
& (Join-Path $root 'tooling/dev-stack/verify.ps1')
if($ValidateOnly){Write-Output 'Frozen RC validation passed; no applications launched.';return}
$processes=@()
if(Test-Path -LiteralPath $state){$processes=@(Get-Content -LiteralPath $state -Raw | ConvertFrom-Json)}
foreach($item in @(
 @{name='Dashboard';archive='Dashboard-139ef002-BUNDLED-LOCAL-ONLY.zip';mode='dashboard';port=51751},
 @{name='Mobile';archive='Mobile-Web-fbd5b271-BUNDLED-LOCAL-ONLY.zip';mode='mobile';port=51752}
)){
 $webRoot=Join-Path $delivery ('serve/'+$item.mode+'/build/web')
 $archive=Join-Path $delivery $item.archive
 if(-not(Test-Path -LiteralPath $webRoot)){Expand-Archive -LiteralPath $archive -DestinationPath $webRoot}
 Add-Type -AssemblyName System.IO.Compression.FileSystem
 $zip=[IO.Compression.ZipFile]::OpenRead($archive)
 try{
  $entries=@($zip.Entries | Where-Object {$_.Name})
  if(@(Get-ChildItem -LiteralPath $webRoot -File -Recurse).Count -ne $entries.Count){throw 'Frozen extraction contains missing/extra files; preserve and inspect.'}
  foreach($entry in $entries){
   $stream=$entry.Open()
   try{$wanted=(Get-FileHash -InputStream $stream -Algorithm SHA256).Hash}finally{$stream.Dispose()}
   $found=(Get-FileHash -LiteralPath (Join-Path $webRoot $entry.FullName) -Algorithm SHA256).Hash
   if($found -ne $wanted){throw 'Extracted file differs from frozen archive; preserve and inspect.'}
   if($entry.FullName -eq 'main.dart.js'){$expected=$wanted}
  }
 }finally{$zip.Dispose()}
 $localStatus=Get-Content -LiteralPath (Join-Path $private 'status.json') -Raw | ConvertFrom-Json
 if(-not([IO.File]::ReadAllText((Join-Path $webRoot 'main.dart.js')).Contains($localStatus.ANON_KEY))){
  throw 'Frozen compiled public key differs from selected local backend. Preserve files; do not substitute credentials.'
 }
 # Do not replace an existing service. Reuse it only after checking served bytes/CSP.
 $reachable=$false
 try{$response=Invoke-WebRequest -Uri "http://127.0.0.1:$($item.port)/main.dart.js" -UseBasicParsing -TimeoutSec 2;$reachable=$true}catch{}
 if(-not $reachable){
  $stamp=[guid]::NewGuid().ToString('N')
  $node=(Get-Command node.exe).Source
  $started=Start-Process -FilePath $node -ArgumentList @('"'+$server+'"','"'+$webRoot+'"',$item.mode,'56821') -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $delivery "$($item.mode)-$stamp.out.log") -RedirectStandardError (Join-Path $delivery "$($item.mode)-$stamp.err.log")
  $native=Get-CimInstance Win32_Process -Filter "ProcessId=$($started.Id)"
  $processes+=@{id=$started.Id;started=$native.CreationDate.ToUniversalTime().ToString('o');webRoot=$webRoot}
  $processes | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $state -Encoding utf8
  for($attempt=0;$attempt -lt 15;$attempt++){
   Start-Sleep -Milliseconds 250
   try{$response=Invoke-WebRequest -Uri "http://127.0.0.1:$($item.port)/main.dart.js" -UseBasicParsing -TimeoutSec 2;$reachable=$true;break}catch{}
  }
 }
 if(-not $reachable){throw 'Frozen web server unavailable; inspect its preserved package log. Existing processes are not replaced.'}
 $body=$response.Content
 if($body -is [string]){$body=[Text.Encoding]::UTF8.GetBytes($body)}
 $hash=[Security.Cryptography.SHA256]::Create()
 try{$actual=([BitConverter]::ToString($hash.ComputeHash([byte[]]$body))).Replace('-','')}finally{$hash.Dispose()}
 if($actual -ne $expected -or $response.Headers['Content-Security-Policy'] -notlike '*http://127.0.0.1:56821*'){
  throw 'Existing service does not match frozen RC/CSP. Preserve it and resolve the port conflict.'
 }
 Write-Output "$($item.name) frozen RC: http://127.0.0.1:$($item.port)/?lang=ar"
 if(-not $NoBrowser){Start-Process "http://127.0.0.1:$($item.port)/?lang=ar"}
}
Write-Output 'Use PlaySpot RC Accounts shortcut for private synthetic login. This is serving readiness, not interactive acceptance.'
