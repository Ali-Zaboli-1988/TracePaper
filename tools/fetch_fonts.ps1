# دانلود فونت‌ها و ساخت خودکار pubspec.yaml و lib/fonts_available.dart
# روش درست اجرا (paste نکن):
#   cd C:\Users\Aliz\Desktop\TracePaper_Zero
#   powershell -ExecutionPolicy Bypass -File tools\fetch_fonts.ps1

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

# مسیر پروژه به‌صورت ثابت تا دیگر به PSScriptRoot وابسته نباشد.
$projectRoot = 'C:\Users\Aliz\Desktop\TracePaper_Zero'
Set-Location $projectRoot

$fontsDir = Join-Path $projectRoot 'assets\fonts'
New-Item -ItemType Directory -Force -Path $fontsDir | Out-Null

# -------------------------------------------------------------------------
# فهرست فونت‌ها
# -------------------------------------------------------------------------
$fonts = @(
  @{ Family='NotoNastaliq';     Google='Noto Nastaliq Urdu';  Dir='notonastaliqurdu'; Files=@('NotoNastaliqUrdu%5Bwght%5D.ttf') },
  @{ Family='Gulzar';           Google='Gulzar';              Dir='gulzar';           Files=@('Gulzar-Regular.ttf') },
  @{ Family='Mirza';            Google='Mirza';               Dir='mirza';            Files=@('Mirza-Regular.ttf') },
  @{ Family='Amiri';            Google='Amiri';               Dir='amiri';            Files=@('Amiri-Regular.ttf') },
  @{ Family='ScheherazadeNew';  Google='Scheherazade New';    Dir='scheherazadenew';  Files=@('ScheherazadeNew-Regular.ttf') },
  @{ Family='Lateef';           Google='Lateef';              Dir='lateef';           Files=@('Lateef-Regular.ttf') },
  @{ Family='Harmattan';        Google='Harmattan';           Dir='harmattan';        Files=@('Harmattan-Regular.ttf') },
  @{ Family='Alkalami';         Google='Alkalami';            Dir='alkalami';         Files=@('Alkalami-Regular.ttf') },
  @{ Family='NotoNaskhArabic';  Google='Noto Naskh Arabic';   Dir='notonaskharabic';  Files=@('NotoNaskhArabic%5Bwght%5D.ttf') },
  @{ Family='MarkaziText';      Google='Markazi Text';        Dir='markazitext';      Files=@('MarkaziText%5Bwght%5D.ttf') },
  @{ Family='ArefRuqaa';        Google='Aref Ruqaa';          Dir='arefruqaa';        Files=@('ArefRuqaa-Regular.ttf') },
  @{ Family='ReemKufi';         Google='Reem Kufi';           Dir='reemkufi';         Files=@('ReemKufi%5Bwght%5D.ttf') },
  @{ Family='NotoKufiArabic';   Google='Noto Kufi Arabic';    Dir='notokufiarabic';   Files=@('NotoKufiArabic%5Bwght%5D.ttf') },
  @{ Family='Qahiri';           Google='Qahiri';              Dir='qahiri';           Files=@('Qahiri-Regular.ttf') },
  @{ Family='Lalezar';          Google='Lalezar';             Dir='lalezar';          Files=@('Lalezar-Regular.ttf') },
  @{ Family='Katibeh';          Google='Katibeh';             Dir='katibeh';          Files=@('Katibeh-Regular.ttf') },
  @{ Family='Rakkas';           Google='Rakkas';              Dir='rakkas';           Files=@('Rakkas-Regular.ttf') },
  @{ Family='Jomhuria';         Google='Jomhuria';            Dir='jomhuria';         Files=@('Jomhuria-Regular.ttf') },
  @{ Family='ElMessiri';        Google='El Messiri';          Dir='elmessiri';        Files=@('ElMessiri%5Bwght%5D.ttf') },
  @{ Family='Changa';           Google='Changa';              Dir='changa';           Files=@('Changa%5Bwght%5D.ttf') },
  @{ Family='Vazirmatn';        Google='Vazirmatn';           Dir='vazirmatn';        Files=@('Vazirmatn%5Bwght%5D.ttf') },
  @{ Family='Cairo';            Google='Cairo';               Dir='cairo';            Files=@('Cairo%5Bslnt%2Cwght%5D.ttf','Cairo%5Bwght%5D.ttf') },
  @{ Family='Tajawal';          Google='Tajawal';             Dir='tajawal';          Files=@('Tajawal-Regular.ttf') },
  @{ Family='Almarai';          Google='Almarai';             Dir='almarai';          Files=@('Almarai-Regular.ttf') },
  @{ Family='Mada';             Google='Mada';                Dir='mada';             Files=@('Mada%5Bwght%5D.ttf') },

  @{ Family='Roboto';           Google='Roboto';              Dir='roboto';           Files=@('Roboto%5Bwdth%2Cwght%5D.ttf') },
  @{ Family='Montserrat';       Google='Montserrat';          Dir='montserrat';       Files=@('Montserrat%5Bwght%5D.ttf') },
  @{ Family='PlayfairDisplay';  Google='Playfair Display';    Dir='playfairdisplay';  Files=@('PlayfairDisplay%5Bwght%5D.ttf') },
  @{ Family='Lobster';          Google='Lobster';             Dir='lobster';          Files=@('Lobster-Regular.ttf') },
  @{ Family='Pacifico';         Google='Pacifico';            Dir='pacifico';         Files=@('Pacifico-Regular.ttf') },
  @{ Family='DancingScript';    Google='Dancing Script';      Dir='dancingscript';    Files=@('DancingScript%5Bwght%5D.ttf') },
  @{ Family='GreatVibes';       Google='Great Vibes';         Dir='greatvibes';       Files=@('GreatVibes-Regular.ttf') },
  @{ Family='BebasNeue';        Google='Bebas Neue';          Dir='bebasneue';        Files=@('BebasNeue-Regular.ttf') },
  @{ Family='Caveat';           Google='Caveat';              Dir='caveat';           Files=@('Caveat%5Bwght%5D.ttf') },
  @{ Family='Oswald';           Google='Oswald';              Dir='oswald';           Files=@('Oswald%5Bwght%5D.ttf') }
)

# -------------------------------------------------------------------------
# توابع کمکی
# -------------------------------------------------------------------------
function Test-FontFile([string]$path) {
  if (-not (Test-Path $path)) { return $false }
  $len = (Get-Item $path).Length
  if ($len -lt 20000) { return $false }
  try {
    $fs = [System.IO.File]::OpenRead($path)
    $buf = New-Object byte[] 4
    [void]$fs.Read($buf, 0, 4)
    $fs.Close()
  } catch { return $false }
  $sig = [BitConverter]::ToString($buf)
  return ($sig -eq '00-01-00-00' -or $sig -eq '4F-54-54-4F' -or
          $sig -eq '74-72-75-65' -or $sig -eq '74-74-63-66')
}

function Save-File([string]$url, [string]$dest) {
  try {
    Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -TimeoutSec 60
    if (Test-FontFile $dest) { return $true }
    Remove-Item $dest -ErrorAction SilentlyContinue
    return $false
  } catch {
    Remove-Item $dest -ErrorAction SilentlyContinue
    return $false
  }
}

$mirrors = @(
  'https://cdn.jsdelivr.net/gh/google/fonts@main/ofl/{0}/{1}',
  'https://fastly.jsdelivr.net/gh/google/fonts@main/ofl/{0}/{1}',
  'https://raw.githubusercontent.com/google/fonts/main/ofl/{0}/{1}'
)

# -------------------------------------------------------------------------
# دانلود
# -------------------------------------------------------------------------
$okFamilies = @()
$failed = @()
$index = 0

foreach ($f in $fonts) {
  $index++
  $family = $f.Family
  $dest = Join-Path $fontsDir "$family.ttf"

  Write-Host ("[{0}/{1}] {2}" -f $index, $fonts.Count, $family) -NoNewline

  if (Test-FontFile $dest) {
    Write-Host '  (already present)' -ForegroundColor DarkGray
    $okFamilies += $family
    continue
  }

  $done = $false
  foreach ($file in $f.Files) {
    foreach ($m in $mirrors) {
      $url = [string]::Format($m, $f.Dir, $file)
      if (Save-File $url $dest) { $done = $true; break }
    }
    if ($done) { break }
  }

  if ($done) {
    Write-Host ('  OK  ({0:N0} KB)' -f ((Get-Item $dest).Length / 1KB)) -ForegroundColor Green
    $okFamilies += $family
  } else {
    Write-Host '  FAILED' -ForegroundColor Red
    $failed += $family
  }
}

# اگر نسخه قدیمی نستعلیق با نام دیگری هست، به نام استاندارد کپی شود
$legacy = Join-Path $fontsDir 'NotoNastaliqUrdu.ttf'
$target = Join-Path $fontsDir 'NotoNastaliq.ttf'
if ((Test-FontFile $legacy) -and -not (Test-FontFile $target)) {
  Copy-Item $legacy $target -Force
  if ($okFamilies -notcontains 'NotoNastaliq') { $okFamilies += 'NotoNastaliq' }
  $failed = $failed | Where-Object { $_ -ne 'NotoNastaliq' }
}

# -------------------------------------------------------------------------
# فونت‌های سفارشی که کاربر خودش در پوشه گذاشته
# -------------------------------------------------------------------------
$known = $fonts | ForEach-Object { $_.Family }
$customEntries = @()

Get-ChildItem -Path (Join-Path $fontsDir '*') -Include *.ttf, *.otf -File |
  ForEach-Object {
    $base = [System.IO.Path]::GetFileNameWithoutExtension($_.Name)
    if ($known -contains $base) { return }
    if ($base -eq 'NotoNastaliqUrdu') { return }
    $safe = ($base -replace '[^A-Za-z0-9]', '')
    if ([string]::IsNullOrWhiteSpace($safe)) { return }
    if (-not (Test-FontFile $_.FullName)) { return }
    $customEntries += @{ Family = $safe; Label = $base; File = $_.Name }
  }

# -------------------------------------------------------------------------
# نوشتن pubspec.yaml
# -------------------------------------------------------------------------
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('name: tracepaper')
[void]$sb.AppendLine('description: "Trace drawings and Persian calligraphy onto paper using your phone camera."')
[void]$sb.AppendLine("publish_to: 'none'")
[void]$sb.AppendLine('version: 1.0.0+1')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('environment:')
[void]$sb.AppendLine('  sdk: ^3.14.2')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('dependencies:')
[void]$sb.AppendLine('  flutter:')
[void]$sb.AppendLine('    sdk: flutter')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('  cupertino_icons: ^1.0.8')
[void]$sb.AppendLine('  camera: ^0.12.2')
[void]$sb.AppendLine('  image_picker: ^1.2.4')
[void]$sb.AppendLine('  shared_preferences:')
[void]$sb.AppendLine('  wakelock_plus:')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('dev_dependencies:')
[void]$sb.AppendLine('  flutter_test:')
[void]$sb.AppendLine('    sdk: flutter')
[void]$sb.AppendLine('  flutter_lints: ^6.0.0')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('flutter:')
[void]$sb.AppendLine('  uses-material-design: true')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('  fonts:')

foreach ($family in $okFamilies) {
  [void]$sb.AppendLine("    - family: $family")
  [void]$sb.AppendLine('      fonts:')
  [void]$sb.AppendLine("        - asset: assets/fonts/$family.ttf")
}
foreach ($c in $customEntries) {
  [void]$sb.AppendLine(("    - family: " + $c.Family))
  [void]$sb.AppendLine('      fonts:')
  [void]$sb.AppendLine(("        - asset: assets/fonts/" + $c.File))
}

Set-Content -Path (Join-Path $projectRoot 'pubspec.yaml') -Value $sb.ToString() -Encoding UTF8

# -------------------------------------------------------------------------
# نوشتن lib/fonts_available.dart
# -------------------------------------------------------------------------
$db = New-Object System.Text.StringBuilder
[void]$db.AppendLine('// This file is generated by tools/fetch_fonts.ps1 - do not edit by hand.')
[void]$db.AppendLine('')
[void]$db.AppendLine('const Set<String> kAvailableFamilies = <String>{')
foreach ($family in $okFamilies) { [void]$db.AppendLine("  '$family',") }
foreach ($c in $customEntries) { [void]$db.AppendLine(("  '" + $c.Family + "',")) }
[void]$db.AppendLine('};')
[void]$db.AppendLine('')
[void]$db.AppendLine('const List<List<String>> kCustomFonts = <List<String>>[')
foreach ($c in $customEntries) {
  $label = $c.Label -replace "'", "\'"
  [void]$db.AppendLine(("  <String>['" + $c.Family + "', '" + $label + "'],"))
}
[void]$db.AppendLine('];')

Set-Content -Path (Join-Path $projectRoot 'lib\fonts_available.dart') -Value $db.ToString() -Encoding UTF8

# -------------------------------------------------------------------------
# گزارش
# -------------------------------------------------------------------------
$totalKb = 0
Get-ChildItem -Path (Join-Path $fontsDir '*') -Include *.ttf, *.otf -File |
  ForEach-Object { $totalKb += $_.Length / 1KB }

Write-Host ''
Write-Host '--------------------------------------------'
Write-Host ("Installed fonts : {0}" -f ($okFamilies.Count + $customEntries.Count))
Write-Host ("Total size      : {0:N0} KB" -f $totalKb)
if ($failed.Count -gt 0) {
  Write-Host ("Failed          : {0}" -f ($failed -join ', ')) -ForegroundColor Yellow
}
Write-Host 'pubspec.yaml and lib/fonts_available.dart were regenerated.'
Write-Host '--------------------------------------------'