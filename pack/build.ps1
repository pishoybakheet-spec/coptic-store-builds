param(
  [Parameter(Mandatory = $true)][string]$Layout,
  [Parameter(Mandatory = $true)][string]$OutName,
  [Parameter(Mandatory = $true)][string]$Version,
  [Parameter(Mandatory = $true)][string]$DisplayName,
  [Parameter(Mandatory = $true)][string]$PublisherDisplayName,
  [Parameter(Mandatory = $true)][string]$Identity,
  [Parameter(Mandatory = $true)][string]$Publisher,
  [string]$IconSource = ''
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path $PSScriptRoot\..
$layoutPath = Join-Path $root $Layout
$appPath = Join-Path $layoutPath 'app'
$assetsDst = Join-Path $layoutPath 'Assets'
New-Item -ItemType Directory -Force -Path $assetsDst | Out-Null

# ---- tile images, generated from the app's own icon -------------------------
if (-not $IconSource) {
  $candidates = @(
    (Join-Path $appPath 'icons\icon-512.png'),
    (Join-Path $appPath 'assets\icon-512.png'),
    (Join-Path $appPath 'icon-512.png')
  )
  $IconSource = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $IconSource) { throw 'no source icon found for tile images' }

Add-Type -AssemblyName System.Drawing
function New-Tile([string]$name, [int]$w, [int]$h, [string]$bg) {
  $src = [System.Drawing.Image]::FromFile((Resolve-Path $IconSource))
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = 'HighQualityBicubic'
  $g.PixelOffsetMode = 'HighQuality'
  $g.Clear([System.Drawing.ColorTranslator]::FromHtml($bg))
  $scale = [Math]::Min($w / $src.Width, $h / $src.Height) * 0.72
  $dw = [int]($src.Width * $scale); $dh = [int]($src.Height * $scale)
  $x = [int](($w - $dw) / 2); $y = [int](($h - $dh) / 2)
  $g.DrawImage($src, $x, $y, $dw, $dh)
  $g.Dispose()
  $bmp.Save((Join-Path $assetsDst $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose(); $src.Dispose()
  Write-Host "tile $name ${w}x${h}"
}

New-Tile 'StoreLogo.png'            50  50  '#f7f4ee'
New-Tile 'Square44x44Logo.png'      44  44  '#f7f4ee'
New-Tile 'Square71x71Logo.png'      71  71  '#f7f4ee'
New-Tile 'Square150x150Logo.png'   150 150  '#f7f4ee'
New-Tile 'Square310x310Logo.png'   310 310  '#f7f4ee'
New-Tile 'Wide310x150Logo.png'     310 150  '#f7f4ee'
New-Tile 'SplashScreen.png'        620 300  '#f7f4ee'

# ---- package manifest ------------------------------------------------------
$manifest = @"
<?xml version="1.0" encoding="utf-8"?>
<Package
  xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
  xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
  xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
  IgnorableNamespaces="uap rescap">

  <Identity Name="$Identity" Publisher="$Publisher" Version="$Version" ProcessorArchitecture="x64" />
  <Properties>
    <DisplayName>$DisplayName</DisplayName>
    <PublisherDisplayName>$PublisherDisplayName</PublisherDisplayName>
    <Logo>Assets\StoreLogo.png</Logo>
  </Properties>

  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.17763.0" MaxVersionTested="10.0.22621.0" />
  </Dependencies>

  <Resources>
    <Resource Language="ar-eg" />
    <Resource Language="en-us" />
  </Resources>

  <Applications>
    <Application Id="App" Executable="host\CopticHost.exe" EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements
        DisplayName="$DisplayName"
        Description="$DisplayName"
        BackgroundColor="transparent"
        Square150x150Logo="Assets\Square150x150Logo.png"
        Square44x44Logo="Assets\Square44x44Logo.png">
        <uap:DefaultTile Wide310x150Logo="Assets\Wide310x150Logo.png" Square71x71Logo="Assets\Square71x71Logo.png" Square310x310Logo="Assets\Square310x310Logo.png" />
        <uap:SplashScreen Image="Assets\SplashScreen.png" />
      </uap:VisualElements>
    </Application>
  </Applications>

  <Capabilities>
    <rescap:Capability Name="runFullTrust" />
  </Capabilities>
</Package>
"@
Set-Content -Path (Join-Path $layoutPath 'AppxManifest.xml') -Value $manifest -Encoding UTF8

# ---- pack ------------------------------------------------------------------
$makeappx = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\bin' -Recurse -Filter makeappx.exe -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match '\\x64\\' } | Sort-Object FullName -Descending | Select-Object -First 1
if (-not $makeappx) { throw 'makeappx.exe not found on the runner' }

$outDir = Join-Path $root 'out'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$msix = Join-Path $outDir "$OutName-$Version-x64.msix"
if (Test-Path $msix) { Remove-Item $msix -Force }

& $makeappx.FullName pack /d $layoutPath /p $msix /o
if ($LASTEXITCODE -ne 0) { throw "makeappx failed with $LASTEXITCODE" }
Get-Item $msix | Select-Object FullName, Length
