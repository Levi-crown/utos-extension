# Sets up Utos for this Windows user: downloads it, gets Node.js if needed, and tells the browsers where the helper is.
#   irm https://raw.githubusercontent.com/Levi-crown/utos-extension/main/install.ps1 | iex
# Undo: ~\Utos\install.ps1 -Uninstall
param([switch]$Uninstall)
& {
  param($Uninstall, $Here)
  $ErrorActionPreference = "Stop"; $ProgressPreference = "SilentlyContinue"
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
  $name = "com.utos.gemini"
  $keys = "Google\Chrome", "Microsoft\Edge", "BraveSoftware\Brave-Browser", "Vivaldi", "Opera Software", "Chromium" | ForEach-Object { "HKCU:\Software\$_\NativeMessagingHosts\$name" }
  if ($Uninstall) { $keys | Where-Object { Test-Path $_ } | Remove-Item; "Removed. You can now remove Utos on the extensions page of your browser and delete its folder."; return }

  $tmp = Join-Path ([IO.Path]::GetTempPath()) "utos-$([Guid]::NewGuid())"
  New-Item -ItemType Directory $tmp | Out-Null
  try {
    if ($Here -and (Test-Path (Join-Path $Here "extension\manifest.json"))) { $dir = $Here } # run from an extracted zip
    else {
      $dir = if ($env:UTOS_DIR) { $env:UTOS_DIR } else { Join-Path $HOME "Utos" }
      $from = if ($env:UTOS_FROM) { $env:UTOS_FROM } else { "https://github.com/Levi-crown/utos-extension/archive/refs/heads/main.zip" }
      "Downloading Utos..."
      Invoke-WebRequest $from -OutFile "$tmp\utos.zip" -UseBasicParsing
      Expand-Archive "$tmp\utos.zip" "$tmp\new"
      $new = (Get-ChildItem "$tmp\new" -Recurse -Filter manifest.json | Select-Object -First 1).Directory.Parent.FullName
      New-Item -ItemType Directory -Force $dir | Out-Null
      foreach ($part in "extension", "host") { # only what this script put there
        $old = Join-Path $dir $part
        if (Test-Path $old) { Rename-Item $old "$part.old-$([Guid]::NewGuid())" } # an open panel keeps files in use: they can move, but not go
        Copy-Item (Join-Path $new $part) $old -Recurse
      }
      Get-ChildItem $dir -Directory | Where-Object { $_.Name -match "^(extension|host)\.old-[0-9a-f-]{36}$" } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue # what is still in use goes with the next update
      foreach ($part in "LICENSE", "install.ps1") { Copy-Item (Join-Path $new $part) $dir -Force }
    }

    $node = (Get-Command node -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    if (-not (Test-Path "$dir\node\node.exe") -and ($env:UTOS_NODE_TEST -or -not $node -or [int]((& $node -v) -replace '^v(\d+).*', '$1') -lt 20)) {
      "Downloading Node.js (only for Utos, no administrator needed)..."
      $arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "x64" }
      $base = "https://nodejs.org/dist/latest-v24.x"
      $sums = (Invoke-WebRequest "$base/SHASUMS256.txt" -UseBasicParsing).Content
      if ($sums -is [byte[]]) { $sums = [Text.Encoding]::UTF8.GetString($sums) }
      if ($sums -notmatch "([0-9a-f]{64})\s+(node-v[\d.]+-win-$arch)\.zip") { throw "Node.js for this computer was not found. Install it from https://nodejs.org and run this again." }
      $sum = $Matches[1]; $pack = $Matches[2]
      Invoke-WebRequest "$base/$pack.zip" -OutFile "$tmp\node.zip" -UseBasicParsing
      if ((Get-FileHash "$tmp\node.zip" -Algorithm SHA256).Hash -ne $sum) { throw "The Node.js download is damaged. Run this again." }
      Expand-Archive "$tmp\node.zip" "$tmp\node"
      New-Item -ItemType Directory -Force "$dir\node" | Out-Null
      Copy-Item "$tmp\node\$pack\node.exe", "$tmp\node\$pack\LICENSE" "$dir\node"
    }

    $file = Join-Path $dir "host\$name.json"
    $json = @{ name = $name; description = "Utos helper"; type = "stdio"; path = (Join-Path $dir "host\host.bat"); allowed_origins = @("chrome-extension://khinajdlkmilhdhbbhdcdglkbcncommd/") } | ConvertTo-Json
    [IO.File]::WriteAllText($file, $json)
    if (-not $env:UTOS_NO_BROWSER) { foreach ($key in $keys) { New-Item $key -Force | Out-Null; Set-Item $key $file } }
  } finally { Remove-Item $tmp -Recurse -Force }

  $ext = Join-Path $dir "extension"
  $copied = try { Set-Clipboard $ext; " (copied, so you can paste it)" } catch { "" }
  ""
  "Utos is ready. One step is left, in your browser:"
  "  1. Open chrome://extensions  (Edge: edge://extensions, Brave: brave://extensions)"
  "  2. Turn on Developer mode"
  "  3. Click Load unpacked and choose this folder$($copied):"
  "     $ext"
  "Already added? Press the reload button on Utos there."
} $Uninstall $PSScriptRoot
