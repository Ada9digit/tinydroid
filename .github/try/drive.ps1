Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class U {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, int d, IntPtr e);
}
"@
[U]::SetProcessDPIAware() | Out-Null
New-Item -ItemType Directory -Force shots | Out-Null
$exe = (Get-ChildItem tinydroid-windows\tinydroid-v*.exe | Select-Object -First 1).FullName
$log = "shots\log.txt"
function Say($t) { $t | Tee-Object -Append $log }
function Shot($n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $m = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($m); $g.CopyFromScreen(0, 0, 0, 0, $m.Size)
  $m.Save("$pwd\shots\$n.png"); $g.Dispose(); $m.Dispose()
}
function Click($x, $y) { [U]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 150; [U]::mouse_event(2,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 80; [U]::mouse_event(4,0,0,0,[IntPtr]::Zero) }
function Drag($x, $y, $x2, $y2) { [U]::SetCursorPos($x, $y) | Out-Null; [U]::mouse_event(2,0,0,0,[IntPtr]::Zero); 1..12 | ForEach-Object { [U]::SetCursorPos($x + ($x2-$x)*$_/12, $y + ($y2-$y)*$_/12) | Out-Null; Start-Sleep -Milliseconds 25 }; Start-Sleep -Milliseconds 600; [U]::mouse_event(4,0,0,0,[IntPtr]::Zero) }
function Stored { $f = Get-ChildItem tinydroid-windows\storage\dpi, "$env:LOCALAPPDATA\tinydroid*\dpi" -ErrorAction SilentlyContinue | Select-Object -First 1; if ($f) { "$($f.FullName): $(Get-Content $f)" } else { "no dpi file" } }
function Stop-All { Get-Process tinydroid* -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }; Start-Sleep 4; Get-Process tinydroid* -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2 }
foreach ($line in Get-Content .github\try\steps.txt) {
  $a = $line.Trim() -split '\s+'
  switch ($a[0]) {
    'start' { Start-Process $exe -ArgumentList '--locale','en-US'; Say "start" }
    'wait'  { Start-Sleep ([int]$a[1]) }
    'shot'  { Shot $a[1] }
    'click' { Click ([int]$a[1]) ([int]$a[2]) }
    'drag'  { Drag ([int]$a[1]) ([int]$a[2]) ([int]$a[3]) ([int]$a[4]) }
    'stored' { Say "$($a[1]): $(Stored)" }
    'apk'   { if (!(Test-Path chk)) { Expand-Archive tinydroid-check.zip chk }; $h = (Get-ChildItem -Recurse chk -Filter hello.apk | Select-Object -First 1).FullName; Start-Process $exe -ArgumentList "`"$h`""; Say "opened hello.apk" }
    'dpi'   { Set-Content -NoNewline -Encoding ascii tinydroid-windows\storage\dpi $a[1]; Say "wrote: $(Stored)" }
    'seek'  { # from the bottom of Settings upwards, until the checked radio button of the density is there; then tap it
      $done = $false
      for ($n = 0; $n -lt 14 -and !$done; $n++) {
        Shot seek; $m = [System.Drawing.Bitmap]::FromFile("$pwd\shots\seek.png")
        for ($y = 260; $y -lt 600 -and !$done; $y += 2) { $c = $m.GetPixel(588, $y); if ($c.R -lt 70 -and $c.G -gt 55 -and $c.G -lt 120 -and $c.B -gt 160) { $at = $y + 4; $done = $true } }
        $m.Dispose()
        if (!$done) { Drag 512 300 512 480; Start-Sleep 3 }
      }
      if ($done) { Copy-Item shots\seek.png shots\01-before.png; Click 588 $at; Say "tapped the checked choice at y=$at after $n drags" } else { Say "no checked choice found" }
      Remove-Item shots\seek.png
    }
    'reset' { Remove-Item -Recurse -Force tinydroid-windows\storage -ErrorAction SilentlyContinue }
    'prefs' { $f='tinydroid-windows\storage\data\system\prefs'; Say "$($a[1]): $(if (Test-Path $f) { (Get-Content $f) -join ' | ' } else { 'no prefs file' })" }
    'type'  { [System.Windows.Forms.SendKeys]::SendWait($a[1]); Start-Sleep -Milliseconds 500 }
    'stop'  { Stop-All; Say "stopped, processes left: $(@(Get-Process tinydroid* -ErrorAction SilentlyContinue).Count)" }
  }
}
Stop-All
