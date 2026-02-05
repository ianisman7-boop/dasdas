# ===================================================================
# Advanced Autoclicker - Improved Version
# ===================================================================

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32 {
    [DllImport("user32.dll")]
    public static extern short GetAsyncKeyState(int vKey);

    [DllImport("user32.dll")]
    public static extern void mouse_event(int dwFlags, int dx, int dy, int dwData, int dwExtraInfo);

    [DllImport("winmm.dll")]
    public static extern uint timeBeginPeriod(uint uMilliseconds);

    [DllImport("kernel32.dll")]
    public static extern void Sleep(uint dwMilliseconds);
}
"@

# ===================================================================
# CONFIGURATION
# ===================================================================

$targetCPS = 22           # Target clicks per second
$jitterRange = 3          # Random variance in timing (ms)
$burstVariance = 0.15     # CPS variance (15% = 22 CPS can be 19-25)

# ===================================================================
# INITIALIZATION
# ===================================================================

# Enable high precision timing
[Win32]::timeBeginPeriod(1)

# Set process priority (High is safer than RealTime)
$process = [System.Diagnostics.Process]::GetCurrentProcess()
$process.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::High

# Statistics tracking
$stats = @{
    Clicks = 0
    LeftClicks = 0
    RightClicks = 0
    StartTime = Get-Date
}

# Random number generator
$rand = New-Object System.Random

# ===================================================================
# FUNCTIONS
# ===================================================================

function Get-ClickTiming {
    param(
        [int]$baseCPS,
        [int]$jitter,
        [double]$variance
    )
    
    # Add burst variation to CPS
    $actualCPS = $baseCPS * (1 + ($rand.NextDouble() * $variance * 2 - $variance))
    $actualCPS = [Math]::Max(5, [Math]::Min(30, $actualCPS))
    
    # Calculate intervals
    $totalInterval = 1000.0 / $actualCPS
    
    # Split into down and up time (20/80 split is more natural)
    $downTime = [Math]::Max(1, [int]($totalInterval * 0.2) + $rand.Next(-$jitter, $jitter))
    $upTime = [Math]::Max(1, [int]($totalInterval * 0.8) + $rand.Next(-$jitter, $jitter))
    
    return @($downTime, $upTime)
}

function Show-Stats {
    $elapsed = (Get-Date) - $stats.StartTime
    $avgCPS = if ($elapsed.TotalSeconds -gt 0) { 
        [Math]::Round($stats.Clicks / $elapsed.TotalSeconds, 2) 
    } else { 
        0 
    }
    
    Write-Host "`r[Clicks: $($stats.Clicks) | Left: $($stats.LeftClicks) | Right: $($stats.RightClicks) | Avg CPS: $avgCPS | Target: $targetCPS]" -NoNewline -ForegroundColor Cyan
}

function Show-Header {
    Clear-Host
    Write-Host "╔═══════════════════════════════════════════════════════════╗" -ForegroundColor Green
    Write-Host "║         ADVANCED AUTOCLICKER - IMPROVED VERSION           ║" -ForegroundColor Green
    Write-Host "╚═══════════════════════════════════════════════════════════╝" -ForegroundColor Green
    Write-Host ""
    Write-Host "  Controls:" -ForegroundColor Yellow
    Write-Host "  ├─ XBUTTON1 (Side Mouse Button 1): Left Click" -ForegroundColor White
    Write-Host "  ├─ XBUTTON2 (Side Mouse Button 2): Right Click" -ForegroundColor White
    Write-Host "  ├─ Up Arrow: Increase CPS (+1)" -ForegroundColor White
    Write-Host "  ├─ Down Arrow: Decrease CPS (-1)" -ForegroundColor White
    Write-Host "  └─ F12: Exit" -ForegroundColor White
    Write-Host ""
    Write-Host "  Current Settings:" -ForegroundColor Yellow
    Write-Host "  ├─ Target CPS: $targetCPS" -ForegroundColor Cyan
    Write-Host "  ├─ Jitter: ±${jitterRange}ms" -ForegroundColor Cyan
    Write-Host "  └─ Burst Variance: ±$([int]($burstVariance * 100))%" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  Status: " -NoNewline -ForegroundColor Yellow
    Write-Host "ACTIVE" -ForegroundColor Green
    Write-Host "  ─────────────────────────────────────────────────────────" -ForegroundColor DarkGray
    Write-Host ""
}

# ===================================================================
# MAIN LOOP
# ===================================================================

Show-Header

$lastStatsUpdate = Get-Date
$lastCPSChange = Get-Date
$statsUpdateInterval = 100  # Update stats every 100ms

while ($true) {
    # Exit on F12
    if ([Win32]::GetAsyncKeyState(0x7B) -lt 0) {
        Write-Host "`n`n"
        Write-Host "╔═══════════════════════════════════════════════════════════╗" -ForegroundColor Yellow
        Write-Host "║                      SESSION SUMMARY                      ║" -ForegroundColor Yellow
        Write-Host "╚═══════════════════════════════════════════════════════════╝" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "  Total Clicks: $($stats.Clicks)" -ForegroundColor White
        Write-Host "  Left Clicks: $($stats.LeftClicks)" -ForegroundColor White
        Write-Host "  Right Clicks: $($stats.RightClicks)" -ForegroundColor White
        
        $elapsed = (Get-Date) - $stats.StartTime
        Write-Host "  Session Duration: $([int]$elapsed.TotalMinutes)m $($elapsed.Seconds)s" -ForegroundColor White
        
        $avgCPS = if ($elapsed.TotalSeconds -gt 0) { 
            [Math]::Round($stats.Clicks / $elapsed.TotalSeconds, 2) 
        } else { 
            0 
        }
        Write-Host "  Average CPS: $avgCPS" -ForegroundColor White
        Write-Host ""
        break
    }

    # CPS adjustment with cooldown
    $now = Get-Date
    if (($now - $lastCPSChange).TotalMilliseconds -gt 200) {
        if ([Win32]::GetAsyncKeyState(0x26) -lt 0) {  # Up Arrow
            $targetCPS = [Math]::Min(30, $targetCPS + 1)
            Write-Host "`n  CPS adjusted to: $targetCPS" -ForegroundColor Green
            $lastCPSChange = $now
        }
        if ([Win32]::GetAsyncKeyState(0x28) -lt 0) {  # Down Arrow
            $targetCPS = [Math]::Max(5, $targetCPS - 1)
            Write-Host "`n  CPS adjusted to: $targetCPS" -ForegroundColor Green
            $lastCPSChange = $now
        }
    }

    # Check for click triggers
    $leftActive = ([Win32]::GetAsyncKeyState(0x06) -lt 0)   # XBUTTON2
    $rightActive = ([Win32]::GetAsyncKeyState(0x05) -lt 0)  # XBUTTON1

    if ($leftActive -or $rightActive) {
        # Get timing for this click
        $timing = Get-ClickTiming -baseCPS $targetCPS -jitter $jitterRange -variance $burstVariance
        
        # Mouse down
        if ($leftActive) {
            [Win32]::mouse_event(0x02, 0, 0, 0, 0)
            $stats.LeftClicks++
        }
        if ($rightActive) {
            [Win32]::mouse_event(0x08, 0, 0, 0, 0)
            $stats.RightClicks++
        }
        
        [Win32]::Sleep($timing[0])
        
        # Mouse up
        if ($leftActive) {
            [Win32]::mouse_event(0x04, 0, 0, 0, 0)
        }
        if ($rightActive) {
            [Win32]::mouse_event(0x10, 0, 0, 0, 0)
        }
        
        [Win32]::Sleep($timing[1])
        
        $stats.Clicks++
        
        # Update stats display periodically
        if (($now - $lastStatsUpdate).TotalMilliseconds -gt $statsUpdateInterval) {
            Show-Stats
            $lastStatsUpdate = $now
        }
    }
    else {
        [Win32]::Sleep(1)
    }
}
