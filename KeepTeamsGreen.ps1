#
# KeepTeamsGreen.ps1
# Uses WScript.Shell.SendKeys (NumLock x2) → real keyboard event → keeps Teams status green.
# Time slots: 9:30 AM - 12:00 PM and 2:00 PM - 8:00 PM, Monday to Friday.
# Manual lock (Win+L) = Teams shows as Away.
#

Add-Type -Name "PowerMgmt" -Namespace "Win32" -MemberDefinition @"
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern uint SetThreadExecutionState(uint esFlags);
"@

$ES_ACTIVE  = [System.Convert]::ToUInt32(2147483651)  # ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED
$ES_RELEASE = [System.Convert]::ToUInt32(2147483648)  # ES_CONTINUOUS only

function Prevent-DisplayOff { [Win32.PowerMgmt]::SetThreadExecutionState($ES_ACTIVE)  | Out-Null }
function Allow-DisplayOff   { [Win32.PowerMgmt]::SetThreadExecutionState($ES_RELEASE) | Out-Null }

function Is-ScreenLocked {
    return ($null -ne (Get-Process -Name "LogonUI" -ErrorAction SilentlyContinue))
}

function Is-WorkTime {
    $now = Get-Date
    if ($now.DayOfWeek -eq "Saturday" -or $now.DayOfWeek -eq "Sunday") { return $false }
    $t = $now.Hour * 60 + $now.Minute
    # 17h00=1020  17h30=1050  18h00=1080  18h30=1110  19h00=1140  19h30=1170  20h00=1200
    return (($t -ge 570 -and $t -lt 720) -or ($t -ge 840 -and $t -lt 1080))
}

$shell = New-Object -ComObject "WScript.Shell"

Write-Host "[KeepTeamsGreen] Started. Press Ctrl+C to stop."
$wasWorkTime = $false

while ($true) {
    $inWork = Is-WorkTime
    $locked = Is-ScreenLocked

    if ($inWork -and -not $locked) {
        Prevent-DisplayOff
        # Toggle NumLock 2x: state unchanged but generates a real keyboard event
        $shell.SendKeys("{NUMLOCK}")
        Start-Sleep -Milliseconds 300
        $shell.SendKeys("{NUMLOCK}")
        Write-Host "[$(Get-Date -Format HH:mm:ss)] Active - Teams: Available (Green)."
        $wasWorkTime = $true
    } elseif ($inWork -and $locked) {
        Allow-DisplayOff
        Write-Host "[$(Get-Date -Format HH:mm:ss)] Screen locked - Teams: Away."
    } else {
        if ($wasWorkTime) { Allow-DisplayOff; $wasWorkTime = $false }
        Write-Host "[$(Get-Date -Format HH:mm:ss)] Outside working hours - waiting."
    }

    Start-Sleep -Seconds 55
}
