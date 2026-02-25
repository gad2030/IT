# =============================================
#   ADVANCED SYSTEM INFORMATION SCANNER
#   Generates an HTML report on the Desktop
# =============================================

Clear-Host
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "      ADVANCED SYSTEM INFORMATION SCANNER" -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host ""

$reportDate = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$reportFile = "$env:USERPROFILE\Desktop\SystemReport_$(Get-Date -Format 'yyyyMMdd_HHmmss').html"

# -------------------------------------------------------
# 1. Operating System
# -------------------------------------------------------
Write-Host "[1/9] Collecting Operating System info..." -ForegroundColor Yellow
$os = Get-WmiObject Win32_OperatingSystem
$computerSystem = Get-WmiObject Win32_ComputerSystem
$osInfo = [PSCustomObject]@{
    "Computer Name"   = $computerSystem.Name
    "OS Name"         = $os.Caption
    "Version"         = $os.Version
    "Build"           = $os.BuildNumber
    "Architecture"    = $os.OSArchitecture
    "Install Date"    = ([Management.ManagementDateTimeConverter]::ToDateTime($os.InstallDate)).ToString("yyyy-MM-dd")
    "Last Boot"       = ([Management.ManagementDateTimeConverter]::ToDateTime($os.LastBootUpTime)).ToString("yyyy-MM-dd HH:mm:ss")
    "System Dir"      = $os.SystemDirectory
    "Windows Dir"     = $os.WindowsDirectory
    "Registered User" = $os.RegisteredUser
}

# -------------------------------------------------------
# 2. Processor (CPU)
# -------------------------------------------------------
Write-Host "[2/9] Collecting CPU info..." -ForegroundColor Yellow
$cpu = Get-WmiObject Win32_Processor
$cpuInfo = [PSCustomObject]@{
    "Name"               = $cpu.Name
    "Manufacturer"       = $cpu.Manufacturer
    "Cores"              = $cpu.NumberOfCores
    "Logical Processors" = $cpu.NumberOfLogicalProcessors
    "Max Clock Speed"    = "$($cpu.MaxClockSpeed) MHz"
    "L2 Cache (KB)"      = $cpu.L2CacheSize
    "L3 Cache (KB)"      = $cpu.L3CacheSize
    "Socket"             = $cpu.SocketDesignation
    "Status"             = $cpu.Status
}

# -------------------------------------------------------
# 3. Memory (RAM)
# -------------------------------------------------------
Write-Host "[3/9] Collecting RAM info..." -ForegroundColor Yellow
$ramBanks = Get-WmiObject Win32_PhysicalMemory
$totalRam = 0
$ramRows = @()
foreach ($bank in $ramBanks) {
    $capGB = [math]::Round($bank.Capacity / 1GB, 2)
    $totalRam += $capGB
    $memType = switch ($bank.SMBIOSMemoryType) {
        20 { "DDR" }
        21 { "DDR2" }
        22 { "DDR2 FB-DIMM" }
        24 { "DDR3" }
        26 { "DDR4" }
        34 { "DDR5" }
        Default { "Other/Unknown (Type $($bank.SMBIOSMemoryType))" }
    }
    $ramRows += [PSCustomObject]@{
        Slot         = $bank.DeviceLocator
        PartNumber   = ($bank.PartNumber -replace '^\s+|\s+$', '')
        Capacity     = "$capGB GB"
        Type         = $memType
        Speed        = "$($bank.Speed) MHz"
        Manufacturer = ($bank.Manufacturer -replace '^\s+|\s+$', '')
    }
}

# -------------------------------------------------------
# 4. Storage – Physical Disks
# -------------------------------------------------------
Write-Host "[4/9] Collecting Storage info..." -ForegroundColor Yellow
$diskRows = @()
try {
    $disks = Get-PhysicalDisk
    foreach ($disk in $disks) {
        $sizeGB = [math]::Round($disk.Size / 1GB, 2)
        $diskRows += [PSCustomObject]@{
            Name      = $disk.FriendlyName
            MediaType = $disk.MediaType
            BusType   = $disk.BusType
            Health    = $disk.HealthStatus
            Size      = "$sizeGB GB"
            Serial    = $disk.SerialNumber
        }
    }
}
catch {
    $diskRows += [PSCustomObject]@{
        Name = "Could not retrieve (requires elevation)"
        MediaType = "-"; BusType = "-"; Health = "-"; Size = "-"; Serial = "-"
    }
}

# -------------------------------------------------------
# 5. Logical Partitions
# -------------------------------------------------------
Write-Host "[5/9] Collecting Partition info..." -ForegroundColor Yellow
$volumes = Get-WmiObject Win32_LogicalDisk | Where-Object { $_.DriveType -eq 3 }
$partRows = @()
foreach ($vol in $volumes) {
    $totalGB = [math]::Round($vol.Size / 1GB, 2)
    $freeGB = [math]::Round($vol.FreeSpace / 1GB, 2)
    $usedGB = [math]::Round(($vol.Size - $vol.FreeSpace) / 1GB, 2)
    $pct = [math]::Round(($usedGB / $totalGB) * 100, 1)
    $partRows += [PSCustomObject]@{
        Drive      = "$($vol.DeviceID) $($vol.VolumeName)"
        FileSystem = $vol.FileSystem
        Total      = "$totalGB GB"
        Used       = "$usedGB GB ($pct%)"
        Free       = "$freeGB GB"
    }
}

# -------------------------------------------------------
# 6. Network Adapters
# -------------------------------------------------------
Write-Host "[6/9] Collecting Network info..." -ForegroundColor Yellow
$netRows = @()
try {
    $adapters = Get-NetIPAddress -ErrorAction Stop | Where-Object { $_.AddressFamily -eq 'IPv4' -and $_.InterfaceAlias -notlike "*Loopback*" }
    foreach ($a in $adapters) {
        $netRows += [PSCustomObject]@{
            Adapter = $a.InterfaceAlias
            IP      = $a.IPAddress
            Prefix  = $a.PrefixLength
        }
    }
}
catch {
    $netRows += [PSCustomObject]@{ Adapter = "N/A"; IP = "N/A"; Prefix = "N/A" }
}

# MAC Addresses
$macRows = @()
try {
    $nics = Get-NetAdapter -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' }
    foreach ($nic in $nics) {
        $macRows += [PSCustomObject]@{
            Adapter = $nic.Name
            MAC     = $nic.MacAddress
            Speed   = "$([math]::Round($nic.LinkSpeed / 1e6, 0)) Mbps"
            Status  = $nic.Status
        }
    }
}
catch {
    $macRows += [PSCustomObject]@{ Adapter = "N/A"; MAC = "N/A"; Speed = "N/A"; Status = "N/A" }
}

# -------------------------------------------------------
# 7. GPU
# -------------------------------------------------------
Write-Host "[7/9] Collecting GPU info..." -ForegroundColor Yellow
$gpus = Get-WmiObject Win32_VideoController
$gpuRows = @()
foreach ($gpu in $gpus) {
    $vramMB = [math]::Round($gpu.AdapterRAM / 1MB, 0)
    $gpuRows += [PSCustomObject]@{
        Name       = $gpu.Name
        VRAM       = "$vramMB MB"
        Driver     = $gpu.DriverVersion
        Resolution = "$($gpu.CurrentHorizontalResolution) x $($gpu.CurrentVerticalResolution)"
    }
}

# -------------------------------------------------------
# 8. BIOS / Motherboard
# -------------------------------------------------------
Write-Host "[8/9] Collecting BIOS & Motherboard info..." -ForegroundColor Yellow
$bios = Get-WmiObject Win32_BIOS
$board = Get-WmiObject Win32_BaseBoard
$biosInfo = [PSCustomObject]@{
    "BIOS Manufacturer"  = $bios.Manufacturer
    "BIOS Version"       = $bios.SMBIOSBIOSVersion
    "Serial Number"      = $bios.SerialNumber
    "Board Manufacturer" = $board.Manufacturer
    "Board Product"      = $board.Product
    "Board Serial"       = $board.SerialNumber
}

# -------------------------------------------------------
# 9. Installed Software (top 30 by size)
# -------------------------------------------------------
Write-Host "[9/9] Collecting Installed Software (top 30)..." -ForegroundColor Yellow
$software = Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
"HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
Where-Object { $_.DisplayName } |
Sort-Object { [int]($_.EstimatedSize) } -Descending |
Select-Object -First 30
$swRows = @()
foreach ($app in $software) {
    $sizeMB = if ($app.EstimatedSize) { "$([math]::Round($app.EstimatedSize / 1024, 1)) MB" } else { "-" }
    $swRows += [PSCustomObject]@{
        Name      = $app.DisplayName
        Version   = $app.DisplayVersion
        Publisher = $app.Publisher
        Size      = $sizeMB
    }
}

# ===================================================================
#   BUILD HTML REPORT
# ===================================================================
Write-Host ""
Write-Host "Building HTML report..." -ForegroundColor Cyan

function ConvertTo-HtmlTable {
    param([array]$Data)
    if ($Data.Count -eq 0) { return "<p>No data available.</p>" }
    $props = $Data[0].PSObject.Properties.Name
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append('<table><thead><tr>')
    foreach ($p in $props) { [void]$sb.Append("<th>$p</th>") }
    [void]$sb.Append('</tr></thead><tbody>')
    foreach ($row in $Data) {
        [void]$sb.Append('<tr>')
        foreach ($p in $props) { [void]$sb.Append("<td>$($row.$p)</td>") }
        [void]$sb.Append('</tr>')
    }
    [void]$sb.Append('</tbody></table>')
    return $sb.ToString()
}

function ConvertTo-HtmlKeyValue {
    param([PSCustomObject]$Obj)
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append('<table class="kv"><tbody>')
    foreach ($p in $Obj.PSObject.Properties) {
        [void]$sb.Append("<tr><td class='key'>$($p.Name)</td><td>$($p.Value)</td></tr>")
    }
    [void]$sb.Append('</tbody></table>')
    return $sb.ToString()
}

$html = @"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<title>System Report – $($computerSystem.Name)</title>
<style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background: #0f0f1a; color: #e0e0e0; padding: 30px; }
    h1 { text-align: center; font-size: 28px; color: #00d4ff; margin-bottom: 6px; }
    .subtitle { text-align: center; color: #888; font-size: 13px; margin-bottom: 30px; }
    .section { background: #1a1a2e; border-radius: 12px; padding: 20px 24px; margin-bottom: 20px; border: 1px solid #2a2a40; }
    .section h2 { color: #00d4ff; font-size: 18px; margin-bottom: 14px; border-bottom: 1px solid #2a2a40; padding-bottom: 8px; }
    table { width: 100%; border-collapse: collapse; }
    th { background: #16213e; color: #00d4ff; text-align: left; padding: 10px 12px; font-weight: 600; font-size: 13px; }
    td { padding: 8px 12px; border-bottom: 1px solid #2a2a40; font-size: 13px; }
    tr:hover td { background: #16213e44; }
    table.kv td.key { font-weight: 600; color: #00d4ff; width: 200px; }
    .total-bar { background: #16213e; border-radius: 8px; padding: 10px 16px; margin-top: 10px; color: #4ade80; font-weight: 600; }
    .footer { text-align: center; color: #555; font-size: 12px; margin-top: 30px; }
</style>
</head>
<body>
<h1>🖥️ System Information Report</h1>
<p class="subtitle">Generated on $reportDate &nbsp;|&nbsp; $($computerSystem.Name)</p>

<div class="section">
    <h2>📋 Operating System</h2>
    $(ConvertTo-HtmlKeyValue $osInfo)
</div>

<div class="section">
    <h2>⚙️ Processor (CPU)</h2>
    $(ConvertTo-HtmlKeyValue $cpuInfo)
</div>

<div class="section">
    <h2>🧠 Memory (RAM)</h2>
    $(ConvertTo-HtmlTable $ramRows)
    <div class="total-bar">Total Installed RAM: $totalRam GB</div>
</div>

<div class="section">
    <h2>💾 Physical Disks</h2>
    $(ConvertTo-HtmlTable $diskRows)
</div>

<div class="section">
    <h2>📁 Logical Partitions</h2>
    $(ConvertTo-HtmlTable $partRows)
</div>

<div class="section">
    <h2>🌐 Network Adapters (IPv4)</h2>
    $(ConvertTo-HtmlTable $netRows)
</div>

<div class="section">
    <h2>🔗 Active NICs &amp; MAC Addresses</h2>
    $(ConvertTo-HtmlTable $macRows)
</div>

<div class="section">
    <h2>🎮 Graphics (GPU)</h2>
    $(ConvertTo-HtmlTable $gpuRows)
</div>

<div class="section">
    <h2>🔧 BIOS &amp; Motherboard</h2>
    $(ConvertTo-HtmlKeyValue $biosInfo)
</div>

<div class="section">
    <h2>📦 Installed Software (Top 30 by Size)</h2>
    $(ConvertTo-HtmlTable $swRows)
</div>

<p class="footer">Report generated by Advanced System Information Scanner</p>
</body>
</html>
"@

$html | Out-File -FilePath $reportFile -Encoding UTF8

Write-Host ""
Write-Host "==============================================" -ForegroundColor Green
Write-Host "  REPORT SAVED SUCCESSFULLY!" -ForegroundColor Green
Write-Host "  $reportFile" -ForegroundColor White
Write-Host "==============================================" -ForegroundColor Green
Write-Host ""

# Open the report in Chrome
Start-Process "chrome.exe" $reportFile

Write-Host "Report opened in your browser." -ForegroundColor Cyan
Write-Host "Press any key to exit..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
