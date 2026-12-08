# Builds the Android app (APK) from badminton-rules-game.html, with no Gradle.
# Tools live in C:\Users\Administrator\android-build (JDK 17, Android SDK 34, build-tools 34.0.0, fonts).
# Run:  powershell -ExecutionPolicy Bypass -File android-app\build-apk.ps1
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $here
$b    = 'C:\Users\Administrator\android-build'
$jdk  = (Get-ChildItem "$b\jdk-x" -Directory | Select-Object -First 1).FullName
$bt   = "$b\sdk\build-tools\34.0.0"
$jar  = "$b\sdk\platforms\android-34\android.jar"
$w    = "$b\work"                       # ASCII-only build folder (the tools dislike non-ASCII paths)
$env:JAVA_HOME = $jdk; $env:Path = "$jdk\bin;$env:Path"

function Invoke-Step($name, [scriptblock]$cmd) {
  Write-Host "== $name"
  $ErrorActionPreference = 'Continue'   # tools print notes on stderr; judge by exit code only
  & $cmd 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -and $_ -notmatch '^\s*$' } | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "$name failed (exit $LASTEXITCODE)" }
}

# fresh work folder
if (Test-Path $w) { Remove-Item $w -Recurse -Force }
New-Item -ItemType Directory -Force "$w\assets\fonts", "$w\gen", "$w\obj", "$w\dex" | Out-Null
Copy-Item "$here\AndroidManifest.xml" $w
Copy-Item "$here\res" "$w\res" -Recurse
Copy-Item "$here\src" "$w\src" -Recurse
Copy-Item "$b\dl-fonts\*" "$w\assets\fonts"

# page -> app: bundled fonts instead of Google Fonts, hide the "add to home screen" tip
$utf8 = New-Object System.Text.UTF8Encoding($false)
$html = [IO.File]::ReadAllText("$root\badminton-rules-game.html", $utf8)
$fontCss = '<style>' +
  '@font-face{font-family:"Do Hyeon";src:url(fonts/DoHyeon-Regular.ttf)}' +
  '@font-face{font-family:"Gothic A1";font-weight:400;src:url(fonts/GothicA1-Regular.ttf)}' +
  '@font-face{font-family:"Gothic A1";font-weight:700;src:url(fonts/GothicA1-Bold.ttf)}' +
  '@font-face{font-family:"Gothic A1";font-weight:800;src:url(fonts/GothicA1-ExtraBold.ttf)}' +
  '#inst{display:none}</style>'
$html = [regex]::Replace($html, '<link rel="preconnect"[^>]*>\s*<link href="https://fonts\.googleapis\.com[^>]*>', $fontCss)
if ($html -notmatch 'fonts/DoHyeon') { throw 'font swap did not apply' }
[IO.File]::WriteAllText("$w\assets\index.html", $html, $utf8)

Push-Location $w
try {
  Invoke-Step 'compile resources' { & "$bt\aapt2.exe" compile --dir res -o res.zip }
  Invoke-Step 'link'              { & "$bt\aapt2.exe" link -o base.apk -I $jar --manifest AndroidManifest.xml --java gen --min-sdk-version 24 --target-sdk-version 34 --version-code 2 --version-name 1.1 res.zip }
  $srcs = (Get-ChildItem src, gen -Recurse -Filter *.java).FullName
  Invoke-Step 'javac'             { & "$jdk\bin\javac.exe" -nowarn -encoding UTF-8 -source 8 -target 8 -bootclasspath $jar -classpath $jar -d obj $srcs }
  $classes = (Get-ChildItem obj -Recurse -Filter *.class).FullName
  Invoke-Step 'dex'               { & "$bt\d8.bat" --release --min-api 24 --lib $jar --output dex $classes }
  Push-Location dex
  Invoke-Step 'add dex'           { & "$bt\aapt.exe" add ..\base.apk classes.dex | Out-Null }
  Pop-Location
  # assets added one by one with forward slashes (aapt2 -A writes "fonts\x.ttf" on Windows, which Android can't find)
  $assets = Get-ChildItem assets -Recurse -File | ForEach-Object { $_.FullName.Substring($w.Length + 1).Replace('\', '/') }
  Invoke-Step 'add assets'        { & "$bt\aapt.exe" add base.apk $assets | Out-Null }
  $bad = & "$bt\aapt.exe" list base.apk | Where-Object { $_ -match '\\' }
  if ($bad) { throw "backslash in APK paths: $bad" }
  Invoke-Step 'zipalign'          { & "$bt\zipalign.exe" -p -f 4 base.apk aligned.apk }

  # signing key: made once, then reused (an update must be signed with the same key)
  $ks = "$b\keystore\badminton.jks"; $pwf = "$b\keystore\password.txt"
  if (-not (Test-Path $ks)) {
    New-Item -ItemType Directory -Force "$b\keystore" | Out-Null
    $pw = -join ((48..57 + 65..90 + 97..122) | Get-Random -Count 24 | ForEach-Object { [char]$_ })
    [IO.File]::WriteAllText($pwf, $pw)
    Invoke-Step 'make key' { & "$jdk\bin\keytool.exe" -genkeypair -keystore $ks -alias badminton -keyalg RSA -keysize 2048 -validity 10000 -storepass $pw -keypass $pw -dname "CN=Badminton Umpire App" }
  }
  $pw = [IO.File]::ReadAllText($pwf).Trim()
  Invoke-Step 'sign'   { & "$bt\apksigner.bat" sign --ks $ks --ks-key-alias badminton --ks-pass "pass:$pw" --key-pass "pass:$pw" --out signed.apk aligned.apk }
  Invoke-Step 'verify' { & "$bt\apksigner.bat" verify signed.apk }
} finally { Pop-Location }

$out = Join-Path $root '배드민턴심판학교.apk'
Copy-Item "$w\signed.apk" $out -Force
Write-Host ("== done: {0} ({1:N1} MB)" -f $out, ((Get-Item $out).Length / 1MB))
