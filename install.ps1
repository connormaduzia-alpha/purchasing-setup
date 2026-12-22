# Purchasing for Windows: the installer. The setup guide gives the one line that runs it, pasted into
# PowerShell:
#   irm https://raw.githubusercontent.com/connormaduzia-alpha/purchasing-setup/main/install.ps1 | iex
#
# It downloads the app for this PC's chip, checks the download against its SHA-256, and puts it in
# your own user folder (%LOCALAPPDATA%\Purchasing). No admin rights, no password. Run it again any time
# to repair or update: your settings, spending history and Google sign-in stay as they are.
# Everything is inside one block that only runs once the whole file has arrived, so a download that
# stops halfway does nothing, and a problem never closes your PowerShell window.
# Keep this file plain ASCII: Windows PowerShell reads a file without a BOM in the old code page.
& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'
  $tmp = $null
  try {
    function Stop-Install([string]$Why) { throw "PURCHASING::$Why" }

    if ($env:OS -ne 'Windows_NT') { Stop-Install 'This installer is for Windows. On a Mac, use the Mac steps in the setup guide.' }
    $base = 'https://raw.githubusercontent.com/connormaduzia-alpha/purchasing-setup/main'
    if ($env:PURCHASING_SETUP_BASE) { $base = $env:PURCHASING_SETUP_BASE.TrimEnd('/') }
    $channel = 'stable'
    if ($env:PURCHASING_CHANNEL) { $channel = $env:PURCHASING_CHANNEL }
    if ($channel -ne 'stable' -and $channel -ne 'beta') { Stop-Install "Unknown channel `"$channel`". Use stable or beta." }
    # Windows' own 64-bit programs, even when this is the 32-bit "Windows PowerShell (x86)": there
    # System32 is the 32-bit folder, and a 32-bit setup.ps1 can't see where Purchasing runs from.
    $sys = Join-Path $env:SystemRoot 'System32'
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) { $sys = Join-Path $env:SystemRoot 'Sysnative' }

    # Windows 11 is what it is tested on. Windows 10 22H2 should work the same, so it is let through
    # with a note; anything older is refused.
    $build = [Environment]::OSVersion.Version.Build
    if ($build -lt 19045) {
      Stop-Install 'Purchasing needs Windows 11, and this PC has an older Windows. Update it in Settings, then Windows Update, then paste the line again.'
    }
    # Not with "Run as administrator", unless User Account Control is off (then every window is).
    $lua = 1
    try { $lua = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'EnableLUA' -ErrorAction Stop).EnableLUA } catch { }
    $me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if ($env:PURCHASING_TEST -ne '1' -and $lua -ne 0 -and $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
      Stop-Install 'This PowerShell window was opened with "Run as administrator". Close it, open PowerShell the usual way, and paste the line again.'
    }

    # Smart App Control only lets signed apps run, and Purchasing isn't signed yet.
    $sac = $null
    try { $sac = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -Name 'VerifiedAndReputablePolicyState' -ErrorAction Stop).VerifiedAndReputablePolicyState } catch { }
    if ($sac -eq 1) {
      Stop-Install 'Smart App Control is on in this PC, and it blocks apps that are not signed yet, like Purchasing. Nothing was installed. Tell Connor; do not turn Smart App Control off for this.'
    }

    $arch = ''
    try { $arch = [string][System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture } catch { }
    if (-not $arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
    switch -regex ($arch) {
      '^(?i)arm64$' { $arch = 'arm64' }
      '^(?i)(x64|amd64)$' { $arch = 'x64' }
      default { Stop-Install "Purchasing needs a 64-bit PC, and this one reports $arch. Tell Connor." }
    }

    $wc = New-Object Net.WebClient
    $text = ''
    try { $text = $wc.DownloadString("$base/$channel.json") } catch {
      Stop-Install "Couldn't reach the Purchasing download. Check this PC's internet connection, then paste the line again."
    }
    $entry = $null
    $version = ''
    try { $manifest = $text | ConvertFrom-Json; $version = [string]$manifest.version; $entry = $manifest.("win-$arch") } catch { }
    $url = ''; $sha = ''
    if ($entry) { $url = [string]$entry.url; $sha = [string]$entry.sha256 }
    if ($version -notmatch '^\d+\.\d+\.\d+$' -or $sha -notmatch '^[0-9a-f]{64}$') {
      if ($version -match '^\d+\.\d+\.\d+$' -and -not $entry) { Stop-Install "There's no Windows download of Purchasing $version yet. Tell Connor." }
      Stop-Install "The Purchasing download list couldn't be read. Try again in a few minutes; if it keeps happening, tell Connor."
    }
    # Downloads come only from the releases of the purchasing-setup repo (or, for a test, from wherever
    # PURCHASING_SETUP_BASE points).
    if (-not $url.StartsWith('https://github.com/connormaduzia-alpha/purchasing-setup/releases/download/') -and -not $env:PURCHASING_SETUP_BASE) {
      Stop-Install "The Purchasing download list points somewhere unexpected. Don't continue; tell Connor."
    }

    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('purchasing-' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $tmp
    $zip = Join-Path $tmp 'purchasing.zip'
    Write-Host "Downloading Purchasing $version..."
    try { $wc.DownloadFile($url, $zip) } catch {
      Stop-Install "The download stopped partway. Check this PC's internet connection, then paste the line again."
    }
    $got = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
    if ($got -ne $sha) {
      Stop-Install "The download didn't arrive whole, so nothing was installed. Paste the line again; if it keeps happening, tell Connor."
    }

    $unpacked = Join-Path $tmp 'unpacked'
    $null = New-Item -ItemType Directory -Path $unpacked
    # tar reads its arguments in the PC's old code page, which may lack letters in the user folder's
    # name, so it gets short names from inside the folder. If it fails, .NET's own unzip does it.
    $tar = Join-Path $sys 'tar.exe'
    $done = $false
    if (Test-Path -LiteralPath $tar) {
      Push-Location -LiteralPath $tmp
      try { & $tar -xf 'purchasing.zip' -C 'unpacked'; $done = ($LASTEXITCODE -eq 0) } catch { $done = $false } finally { Pop-Location }
    }
    if (-not $done) {
      Remove-Item -LiteralPath $unpacked -Recurse -Force -ErrorAction SilentlyContinue
      Add-Type -AssemblyName System.IO.Compression.FileSystem
      [IO.Compression.ZipFile]::ExtractToDirectory($zip, $unpacked)
    }
    $setup = Join-Path $unpacked 'Purchasing\setup.ps1'
    if (-not (Test-Path -LiteralPath $setup)) { Stop-Install "The download wasn't what was expected, so nothing was installed. Tell Connor." }

    if ($build -lt 22000) {
      Write-Host 'Note: this PC has Windows 10. Purchasing is tested on Windows 11; if something looks wrong, tell Connor.'
    }
    if ($sac -eq 2) {
      Write-Host 'Note: Smart App Control is checking this PC (evaluation mode). If Windows switches it on later, Purchasing will stop opening; tell Connor if that happens.'
    }
    $ps = Join-Path $sys 'WindowsPowerShell\v1.0\powershell.exe'
    & $ps -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $setup
  } catch {
    $why = [string]$_.Exception.Message
    Write-Host ''
    if ($why.StartsWith('PURCHASING::')) {
      Write-Host $why.Substring(12)
    } else {
      Write-Host "Purchasing couldn't be installed ($why). Paste the line again; if it keeps happening, send Connor this message."
    }
  } finally {
    if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  }
}
