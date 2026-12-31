# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Starts the Windows exe in a window, times the start, takes screenshots, clicks and
# closes it by its own process id. Use tools/bench/win_drive.sh, which takes the shared
# window lock first. Needs a desktop session that is unlocked and not covered.
#
# Steps are words joined by | (a pipe), run in order:
#   wait:<seconds>               wait
#   front                        bring the window to the front (may wait while the app is busy)
#   shot:<name>                  save <OutDir>\<name>.png (the window's drawn area)
#   click:<x>,<y>                click at a fraction of the drawn area, such as click:0.5,0.62
#   drag:<x1>,<y1>,<x2>,<y2>     press, move and release (fractions)
#   wheel:<x>,<y>,<clicks>       turn the mouse wheel at a point (positive is up, zoom in)
#   timeline:<name>:<seconds>[:<limit>]  watch the picture from now on, print when it left the
#                                start-up look and when it settled (see below)
#   script:<file>                after the other steps, keep running steps appended to <file>, one
#                                per line, until a line "end" (to drive the window by hand)
# Prints "TIME <name> <seconds since launch>" lines. Never ends any process but its own child.
#
# timeline: samples a small picture every 0.1 s. "first" is the first sample that differs from
# the first sample by more than <limit> (mean difference out of 255, default 12): the first
# frame that is not the start-up picture. "settled" is the first sample from which every later
# sample is within <limit> of the last one. Animation never stops, so settled is a rough value;
# read the series too.
param(
	[Parameter(Mandatory = $true)][string]$Exe,
	[Parameter(Mandatory = $true)][string]$OutDir,
	[Parameter(Mandatory = $true)][string]$Steps,
	[int]$Width = 1280,
	[int]$Height = 720,
	[int]$MaxSeconds = 900,
	[string]$LogFile = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class W32 {
	[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
	[StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
	[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
	[DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
	[DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
	[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
	[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
	[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
	[DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
}
"@
[void][W32]::SetProcessDPIAware()
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$clock = [System.Diagnostics.Stopwatch]::StartNew()
$argList = @('--windowed', '--resolution', "${Width}x${Height}", '--position', '40,40')
if ($LogFile -ne '') { $argList += @('--log-file', ('"' + $LogFile + '"')) }
$proc = Start-Process -FilePath $Exe -ArgumentList $argList -PassThru
Write-Output "PID $($proc.Id)"
$script:hwnd = [IntPtr]::Zero
$script:feed = ''

function Get-Area {
	$r = New-Object W32+RECT
	[void][W32]::GetClientRect($script:hwnd, [ref]$r)
	$p = New-Object W32+POINT
	[void][W32]::ClientToScreen($script:hwnd, [ref]$p)
	return @{ X = $p.X; Y = $p.Y; W = $r.Right; H = $r.Bottom }
}
function Get-Frame([int]$tw, [int]$th) {
	$a = Get-Area
	if ($a.W -le 0 -or $a.H -le 0) { return $null }
	$bmp = New-Object System.Drawing.Bitmap($a.W, $a.H)
	$g = [System.Drawing.Graphics]::FromImage($bmp)
	$g.CopyFromScreen($a.X, $a.Y, 0, 0, (New-Object System.Drawing.Size($a.W, $a.H)))
	$g.Dispose()
	if ($tw -le 0) { return $bmp }
	$small = New-Object System.Drawing.Bitmap($tw, $th)
	$g2 = [System.Drawing.Graphics]::FromImage($small)
	$g2.InterpolationMode = 'HighQualityBilinear'
	$g2.DrawImage($bmp, 0, 0, $tw, $th)
	$g2.Dispose()
	$bmp.Dispose()
	return $small
}
function Get-Diff($a, $b) {
	$sum = 0.0
	for ($y = 0; $y -lt $a.Height; $y++) {
		for ($x = 0; $x -lt $a.Width; $x++) {
			$p = $a.GetPixel($x, $y); $q = $b.GetPixel($x, $y)
			$sum += [Math]::Abs($p.R - $q.R) + [Math]::Abs($p.G - $q.G) + [Math]::Abs($p.B - $q.B)
		}
	}
	return $sum / ($a.Width * $a.Height * 3)
}
function Move-To([double]$fx, [double]$fy) {
	$a = Get-Area
	[void][W32]::SetCursorPos([int]($a.X + $fx * $a.W), [int]($a.Y + $fy * $a.H))
}
function Run-Step([string]$step) {
	$proc.Refresh()
	if ($proc.HasExited) { throw "The exe ended with code $($proc.ExitCode) during step $step." }
	$kind, $arg = $step.Split(':', 2)
	switch ($kind) {
		'wait' { Start-Sleep -Milliseconds ([int](1000 * [double]$arg)) }
		'front' { [void][W32]::SetForegroundWindow($script:hwnd) }
		'shot' {
			$bmp = Get-Frame 0 0
			$file = Join-Path $OutDir "$arg.png"
			$bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
			$bmp.Dispose()
			Write-Output "SHOT $file"
		}
		'click' {
			$v = $arg.Split(',')
			Move-To ([double]$v[0]) ([double]$v[1])
			Start-Sleep -Milliseconds 300
			[W32]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
			Start-Sleep -Milliseconds 150
			[W32]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
		}
		'drag' {
			$v = $arg.Split(',')
			Move-To ([double]$v[0]) ([double]$v[1])
			Start-Sleep -Milliseconds 300
			[W32]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
			for ($i = 1; $i -le 12; $i++) {
				Move-To ([double]$v[0] + ([double]$v[2] - [double]$v[0]) * $i / 12) ([double]$v[1] + ([double]$v[3] - [double]$v[1]) * $i / 12)
				Start-Sleep -Milliseconds 40
			}
			[W32]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
		}
		'wheel' {
			$v = $arg.Split(',')
			Move-To ([double]$v[0]) ([double]$v[1])
			Start-Sleep -Milliseconds 200
			for ($i = 0; $i -lt [Math]::Abs([int]$v[2]); $i++) {
				[W32]::mouse_event(0x0800, 0, 0, [uint32]([Math]::Sign([int]$v[2]) * 120), [UIntPtr]::Zero)
				Start-Sleep -Milliseconds 120
			}
		}
		'timeline' {
			$v = $arg.Split(':')
			$name = $v[0]
			$secs = [double]$v[1]
			$limit = 12.0
			if ($v.Length -gt 2) { $limit = [double]$v[2] }
			$times = New-Object System.Collections.Generic.List[double]
			$frames = New-Object System.Collections.Generic.List[object]
			$begin = $clock.Elapsed.TotalSeconds
			while ($clock.Elapsed.TotalSeconds - $begin -lt $secs) {
				$f = Get-Frame 48 27
				if ($null -ne $f) { $times.Add($clock.Elapsed.TotalSeconds); $frames.Add($f) }
				Start-Sleep -Milliseconds 100
			}
			$last = $frames[$frames.Count - 1]
			$first = $frames[0]
			$first_t = $null
			$dfirst = New-Object 'double[]' $frames.Count
			$dlast = New-Object 'double[]' $frames.Count
			for ($i = 0; $i -lt $frames.Count; $i++) {
				$dfirst[$i] = Get-Diff $frames[$i] $first
				$dlast[$i] = Get-Diff $frames[$i] $last
				if ($null -eq $first_t -and $dfirst[$i] -ge $limit) { $first_t = $times[$i] }
			}
			$settled = $times[$times.Count - 1]
			for ($i = $frames.Count - 1; $i -ge 0; $i--) {
				if ($dlast[$i] -ge $limit) { break }
				$settled = $times[$i]
			}
			$series = @()
			$next = 0.0
			for ($i = 0; $i -lt $frames.Count; $i++) {
				if ($times[$i] -ge $next) { $series += ("{0:N1}s:{1:N0}/{2:N0}" -f $times[$i], $dfirst[$i], $dlast[$i]); $next = $times[$i] + 0.5 }
			}
			foreach ($f in $frames) { $f.Dispose() }
			$ft = if ($null -eq $first_t) { 'never' } else { '{0:N2}' -f $first_t }
			Write-Output ("TIME {0} first {1} settled {2:N2} (sampled from {3:N2} s to {4:N2} s, limit {5})" -f $name, $ft, $settled, $begin, $times[$times.Count - 1], $limit)
			Write-Output ("SERIES {0} (seconds:difference from first/from last) {1}" -f $name, ($series -join ' '))
		}
		'script' { $script:feed = $arg }
		default { throw "Unknown step: $step" }
	}
}

try {
	# The window: wait for the handle.
	while ($script:hwnd -eq [IntPtr]::Zero) {
		$proc.Refresh()
		if ($proc.HasExited) { throw "The exe ended with code $($proc.ExitCode) before it showed a window." }
		$script:hwnd = $proc.MainWindowHandle
		if ($script:hwnd -eq [IntPtr]::Zero) { Start-Sleep -Milliseconds 20 }
		if ($clock.Elapsed.TotalSeconds -gt $MaxSeconds) { throw 'No window appeared.' }
	}
	Write-Output ("TIME window {0:N2}" -f $clock.Elapsed.TotalSeconds)
	# Topmost, no move, no size, and asynchronous (0x4000): the window may be busy loading,
	# and a plain call would wait until it answers.
	[void][W32]::SetWindowPos($script:hwnd, [IntPtr](-1), 0, 0, 0, 0, 0x4003)

	$list = New-Object System.Collections.Generic.List[string]
	foreach ($step in $Steps.Split('|')) { $list.Add($step) }
	$done = $false
	$offset = 0
	while (-not $done) {
		foreach ($step in $list.ToArray()) { Run-Step $step }
		$list.Clear()
		if ($script:feed -eq '') { break }
		if (Test-Path -LiteralPath $script:feed) {
			$lines = @(Get-Content -LiteralPath $script:feed)
			for ($i = $offset; $i -lt $lines.Count; $i++) {
				$l = $lines[$i].Trim()
				if ($l -eq 'end') { $done = $true } elseif ($l -ne '') { $list.Add($l) }
			}
			$offset = $lines.Count
		}
		if ($list.Count -eq 0 -and -not $done) { Start-Sleep -Milliseconds 200 }
		if ($clock.Elapsed.TotalSeconds -gt $MaxSeconds) { throw 'Out of time.' }
	}
	# Steps that came in the same read as the "end" line still run.
	foreach ($step in $list.ToArray()) { Run-Step $step }
}
finally {
	# Close by its own process id: ask the window to close, then end this one process if it stays.
	$proc.Refresh()
	if (-not $proc.HasExited) {
		[void]$proc.CloseMainWindow()
		if (-not $proc.WaitForExit(8000)) { Stop-Process -Id $proc.Id -Force }
	}
	Write-Output "EXIT PID $($proc.Id) code $($proc.ExitCode)"
}
