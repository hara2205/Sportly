param([string]$Source=(Split-Path $PSScriptRoot -Parent),
      [string]$OutputDirectory=(Join-Path (Split-Path $Source -Parent) 'Sportly-builds'),
      [switch]$PackageOnly)
$ErrorActionPreference='Stop'
$Source=(Resolve-Path -LiteralPath $Source).Path
$mobile=Join-Path $Source 'UI/sportly_mobile'
$desktop=Join-Path $Source 'UI/sportly_desktop'
$OutputDirectory=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$archive=Join-Path $OutputDirectory ("fit-build-{0:yyyy-MM-dd}.zip" -f (Get-Date))
if(Test-Path -LiteralPath $archive){ throw "Archive exists: $archive. Select another OutputDirectory." }

function Invoke-SportlyFlutter {
    & flutter @args
    if($LASTEXITCODE){ throw "flutter $args failed." }
}
if(!$PackageOnly){
    foreach($dir in @($mobile,$desktop)){
        Push-Location -LiteralPath $dir
        try {
            Invoke-SportlyFlutter clean
            Invoke-SportlyFlutter pub get
            Invoke-SportlyFlutter analyze --no-pub
            Invoke-SportlyFlutter test --no-pub
            if($dir -eq $mobile){
                Invoke-SportlyFlutter build apk --release --no-pub --dart-define=API_BASE_URL=http://10.0.2.2:5000
            } else {
                Invoke-SportlyFlutter build windows --release --no-pub --dart-define=API_BASE_URL=http://localhost:5000
            }
        } finally { Pop-Location }
    }
}
$apk=Join-Path $mobile 'build/app/outputs/flutter-apk/app-release.apk'
$win=Join-Path $desktop 'build/windows/x64/runner/Release'
foreach($file in @($apk,"$win/sportly_desktop.exe","$win/flutter_windows.dll","$win/data/app.so","$win/data/icudtl.dat")){
    if(!(Test-Path -LiteralPath $file -PathType Leaf) -or !(Get-Item -LiteralPath $file).Length){ throw "Missing or empty: $file" }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$forbidden='(^|[\\/])\.env|\.(zip|key|pfx|jks|keystore|pem)$'
$android=[IO.Compression.ZipFile]::OpenRead($apk)
try {
    if($android.Entries.FullName -match $forbidden){ throw 'Unexpected configuration or archive in APK.' }
    foreach($path in 'AndroidManifest.xml','classes.dex','lib/arm64-v8a/libapp.so','lib/x86_64/libapp.so'){
        if(!$android.GetEntry($path)){ throw "Missing APK entry: $path" }
    }
} finally { $android.Dispose() }
$files=@(Get-ChildItem -LiteralPath $win -Force -Recurse -File)
if($files.FullName -match $forbidden){ throw 'Unexpected configuration or archive in Windows build.' }
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$temp=Join-Path $OutputDirectory ("{0}.tmp" -f [guid]::NewGuid())
try {
    $zip=[IO.Compression.ZipFile]::Open($temp,'Create')
    try {
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$apk,'app-release.apk')
        foreach($file in $files){
            $name='Release/'+$file.FullName.Substring($win.Length+1).Replace('\','/')
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$file.FullName,$name)
        }
    } finally { $zip.Dispose() }
    $check=[IO.Compression.ZipFile]::OpenRead($temp)
    try {
        if($check.Entries.Count -ne ($files.Count+1)){ throw 'Incomplete archive.' }
        foreach($entry in $check.Entries){
            $stream=$entry.Open()
            try { $stream.CopyTo([IO.Stream]::Null) } finally { $stream.Dispose() }
        }
    } finally { $check.Dispose() }
    Move-Item -LiteralPath $temp -Destination $archive
    Get-FileHash -LiteralPath $archive -Algorithm SHA256
} finally {
    if(Test-Path -LiteralPath $temp){ Remove-Item -LiteralPath $temp }
}
