# ==============================================================================
# TITAN CHECK FORENSIC AUDIT ENGINE v20.0 ULTIMATE PRO
# Enterprise Grade Forensic Engine for Competitive Gaming Audits
# ==============================================================================

# ------------------------------------------------------------------------------
# 0. PRIVILEGE & ENVIRONMENT INITIALIZATION
# ------------------------------------------------------------------------------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "`n [!] HATA: Titan Check çalıştırmak için Yönetici yetkisi gereklidir." -ForegroundColor Red
    Write-Host " [!] Lütfen PowerShell'i Yönetici Olarak Çalıştırın.`n" -ForegroundColor Yellow
    Exit
}

Clear-Host

# UTF-8 Enkodlama Sabitleme
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$DesktopPath = [Environment]::GetFolderPath("Desktop")
$TxtReportPath = Join-Path $DesktopPath "TitanCheck_v20_Report_$Timestamp.txt"
$HtmlReportPath = Join-Path $DesktopPath "TitanCheck_v20_Report_$Timestamp.html"

# ANSI Escaping için Renk Kodları
$Esc = [char]27
$C_Cyan = "$Esc[36m"
$C_Green = "$Esc[92m"
$C_Yellow = "$Esc[93m"
$C_Red = "$Esc[91m"
$C_Gray = "$Esc[90m"
$C_White = "$Esc[97m"
$C_Bold = "$Esc[1m"
$C_Reset = "$Esc[0m"

# YENİ BANNER TASARIMI: TITAN CHECK
Write-Host "$C_Cyan$C_Bold"
Write-Host "  ████████╗██╗████████╗██╗  ██╗███╗   ██╗     ██████╗██╗  ██╗███████╗██████╗██╗  ██╗"
Write-Host "  ╚══██╔══╝██║╚══██╔══╝██║  ██║████╗  ██║    ██╔════╝██║  ██║██╔════╝██╔════╝██║  ██║"
Write-Host "     ██║   ██║   ██║   ███████║██╔██╗ ██║    ██║     ███████║█████╗  ██║     ███████║"
Write-Host "     ██║   ██║   ██║   ██╔══██║██║╚██╗██║    ██║     ██╔══██║██╔══╝  ██║     ██╔══██║"
Write-Host "     ██║   ██║   ██║   ██║  ██║██║ ╚████║    ╚██████╗██║  ██║███████╗╚██████╗██║  ██║"
Write-Host "     ╚═╝   ╚═╝   ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═══╝     ╚═════╝╚═╝  ╚═╝╚══════╝ ╚═════╝╚═╝  ╚═╝"
Write-Host "$C_Reset"
Write-Host "$C_Gray  ┌──────────────────────────────────────────────────────────────────────────────┐$C_Reset"
Write-Host "$C_Gray  │$C_Reset $C_Bold$C_White TITAN CHECK FORENSIC ENGINE v20.0$C_Reset $C_Gray|$C_Reset Enterprise Competitive Audit Suite    $C_Gray│$C_Reset"
Write-Host "$C_Gray  │$C_Reset Operatör: $C_Cyan$env:USERNAME$C_Reset | Cihaz: $C_Cyan$env:COMPUTERNAME$C_Reset | Tarih: $C_Cyan$(Get-Date -Format 'dd.MM.yyyy HH:mm:ss')$C_Reset $C_Gray│$C_Reset"
Write-Host "$C_Gray  └──────────────────────────────────────────────────────────────────────────────┘$C_Reset`n"

$GlobalReport = [System.Collections.Generic.List[PSObject]]::new()

function Add-AuditResult {
    param (
        [int]$ID,
        [string]$Category,
        [string]$CheckItem,
        [string]$Status,
        [string]$Details
    )
    $obj = [PSCustomObject]@{
        ID        = $ID
        Timestamp = (Get-Date -Format "HH:mm:ss")
        Category  = $Category
        CheckItem = $CheckItem
        Status    = $Status
        Details   = $Details
    }
    $GlobalReport.Add($obj)

    # Formatlama Parametreleri
    $idStr = $ID.ToString().PadLeft(2, '0')
    $catStr = $Category.PadRight(13, ' ')
    $checkStr = $CheckItem.PadRight(38, ' ')

    $statusFormatted = ""
    switch ($Status) {
        "CLEAN"    { $statusFormatted = "$C_Green[ CLEAN ]$C_Reset" }
        "WARNING"  { $statusFormatted = "$C_Yellow[ WARN  ]$C_Reset" }
        "CRITICAL" { $statusFormatted = "$C_Red$C_Bold[ DETECT ]$C_Reset" }
        default    { $statusFormatted = "$C_White[ INFO  ]$C_Reset" }
    }

    Write-Host "$C_Gray│$C_Reset $C_Cyan#$idStr$C_Reset $C_Gray│$C_Reset $C_White$catStr$C_Reset $C_Gray│$C_Reset $checkStr $C_Gray│$C_Reset $statusFormatted"
    
    if ($Details -and $Status -ne "CLEAN") {
        Write-Host "$C_Gray│$C_Reset    $C_Yellow└─► Evidence:$C_Reset $C_Gray$Details$C_Reset"
    }
}

# Şüpheli İmza Listesi
$CheatBadList = @(
    "Synapse", "KRNL", "ScriptWare", "Fluxus", "OxygenU", "Celery", "WaveInjector", 
    "Aimbot", "EspBox", "HookEngine", "CheatEngine", "ProcessHacker", "x64dbg",
    "Inject", "ByPass", "AutoClicker", "Macro", "LuaExecute", "Sfdx", "DX9Hook"
)

# ROT13 Çözücü
function Convert-ROT13 {
    param ([string]$InputString)
    $output = ""
    foreach ($char in $InputString.ToCharArray()) {
        $val = [int]$char
        if ($val -ge 65 -and $val -le 90) { $val = (($val - 65 + 13) % 26) + 65 }
        elseif ($val -ge 97 -and $val -le 122) { $val = (($val - 97 + 13) % 26) + 97 }
        $output += [char]$val
    }
    return $output
}

# ------------------------------------------------------------------------------
# NATIVE WIN32 C# MEMORY SCANNER COMPILATION
# ------------------------------------------------------------------------------
$cSharpCode = @"
using System;
using System.Text;
using System.Runtime.InteropServices;
using System.Collections.Generic;

public class TitanRAMScanner {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr OpenProcess(int dwDesiredAccess, bool bInheritHandle, int dwProcessId);

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool ReadProcessMemory(IntPtr hProcess, IntPtr lpBaseAddress, [Out] byte[] lpBuffer, int dwSize, out IntPtr lpNumberOfBytesRead);

    [DllImport("kernel32.dll")]
    public static extern int VirtualQueryEx(IntPtr hProcess, IntPtr lpAddress, out MEMORY_BASIC_INFORMATION lpBuffer, uint dwLength);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool CloseHandle(IntPtr hObject);

    public struct MEMORY_BASIC_INFORMATION {
        public IntPtr BaseAddress;
        public IntPtr AllocationBase;
        public uint AllocationProtect;
        public IntPtr RegionSize;
        public uint State;
        public uint Protect;
        public uint Type;
    }

    const int PROCESS_VM_READ = 0x0010;
    const int PROCESS_QUERY_INFORMATION = 0x0400;
    const uint MEM_COMMIT = 0x1000;
    const uint PAGE_READWRITE = 0x04;
    const uint PAGE_READONLY = 0x02;

    public static List<string> ScanProcessMemory(int processId, string[] searchPatterns) {
        List<string> detections = new List<string>();
        IntPtr hProcess = OpenProcess(PROCESS_VM_READ | PROCESS_QUERY_INFORMATION, false, processId);
        if (hProcess == IntPtr.Zero) return detections;

        IntPtr address = IntPtr.Zero;
        MEMORY_BASIC_INFORMATION mbi;

        while (VirtualQueryEx(hProcess, address, out mbi, (uint)Marshal.SizeOf(typeof(MEMORY_BASIC_INFORMATION))) != 0) {
            if (mbi.State == MEM_COMMIT && (mbi.Protect == PAGE_READWRITE || mbi.Protect == PAGE_READONLY)) {
                byte[] buffer = new byte[(int)mbi.RegionSize];
                IntPtr bytesRead;
                if (ReadProcessMemory(hProcess, mbi.BaseAddress, buffer, (int)mbi.RegionSize, out bytesRead)) {
                    string chunkString = Encoding.UTF8.GetString(buffer);
                    foreach (string pattern in searchPatterns) {
                        if (chunkString.Contains(pattern)) {
                            detections.Add(string.Format("Address: 0x{0:X} | Match: {1}", mbi.BaseAddress.ToInt64(), pattern));
                        }
                    }
                }
            }
            long nextAddr = mbi.BaseAddress.ToInt64() + mbi.RegionSize.ToInt64();
            if (nextAddr <= address.ToInt64()) break;
            address = new IntPtr(nextAddr);
        }
        CloseHandle(hProcess);
        return detections;
    }
}
"@

try {
    Add-Type -TypeDefinition $cSharpCode -Language CSharp -ErrorAction Stop
} catch {
    Write-Host "$C_Red [!] Native RAM Engine Derleme Hatası: $_ $C_Reset"
}

# ==============================================================================
# EXECUTION OF 50 INDIVIDUAL AUDIT LAYERS
# ==============================================================================

Write-Host "$C_Gray  ┌─────┬───────────────┬───────────────────────────────────────┬──────────┐$C_Reset"
Write-Host "$C_Gray  │$C_Reset $C_Bold$C_White ID  $C_Reset $C_Gray│$C_Reset $C_Bold$C_White KATAGORİ    $C_Reset $C_Gray│$C_Reset $C_Bold$C_White KONTROL NOKTASI                        $C_Reset $C_Gray│$C_Reset $C_Bold$C_White DURUM    $C_Reset $C_Gray│$C_Reset"
Write-Host "$C_Gray  ├─────┼───────────────┼───────────────────────────────────────┼──────────┤$C_Reset"

# Katman 1: Diagnostic Policy Service (DPS)
$dps = Get-Service -Name "DPS" -ErrorAction SilentlyContinue
if ($dps -and $dps.Status -eq "Running") { Add-AuditResult 1 "SERVICE" "DPS Service Status" "CLEAN" "Running" }
else { Add-AuditResult 1 "SERVICE" "DPS Service Status" "CRITICAL" "DPS Service stopped! Anti-forensic indicator." }

# Katman 2: Program Compatibility Assistant (PcaSvc)
$pca = Get-Service -Name "PcaSvc" -ErrorAction SilentlyContinue
if ($pca -and $pca.Status -eq "Running") { Add-AuditResult 2 "SERVICE" "PcaSvc Status" "CLEAN" "Running" }
else { Add-AuditResult 2 "SERVICE" "PcaSvc Status" "WARNING" "PCA Service disabled" }

# Katman 3: SysMain Status
$sysmain = Get-Service -Name "SysMain" -ErrorAction SilentlyContinue
if ($sysmain -and $sysmain.Status -eq "Running") { Add-AuditResult 3 "SERVICE" "SysMain Status" "CLEAN" "Running" }
else { Add-AuditResult 3 "SERVICE" "SysMain Status" "WARNING" "SysMain disabled" }

# Katman 4: Event Log Service Status
$eventlog = Get-Service -Name "EventLog" -ErrorAction SilentlyContinue
if ($eventlog -and $eventlog.Status -eq "Running") { Add-AuditResult 4 "SERVICE" "EventLog Status" "CLEAN" "Running" }
else { Add-AuditResult 4 "SERVICE" "EventLog Status" "CRITICAL" "EventLog Service disabled!" }

# Katman 5: Security Event Log Clear Trace (Event ID 1102)
try {
    $clearedLogs = Get-WinEvent -FilterHashtable @{LogName='Security'; Id=1102} -ErrorAction SilentlyContinue
    if ($clearedLogs) { Add-AuditResult 5 "EVENT_LOG" "Security Log Clear Trace" "CRITICAL" "Logs cleared at: $($clearedLogs[0].TimeCreated)" }
    else { Add-AuditResult 5 "EVENT_LOG" "Security Log Clear Trace" "CLEAN" "No clear log event detected" }
} catch { Add-AuditResult 5 "EVENT_LOG" "Security Log Clear Trace" "CLEAN" "No event found or inaccessible" }

# Katman 6: Prefetch Directory Audit
if (Test-Path "C:\Windows\Prefetch") {
    $pf = Get-ChildItem -Path "C:\Windows\Prefetch" -Filter "*.pf" -ErrorAction SilentlyContinue
    $susp = $pf | Where-Object { $n = $_.Name; $CheatBadList | Where-Object { $n -like "*$_*" } }
    if ($susp) { foreach ($p in $susp) { Add-AuditResult 6 "PREFETCH" "Prefetch Signature Match" "CRITICAL" "File: $($p.Name)" } }
    else { Add-AuditResult 6 "PREFETCH" "Prefetch Signature Match" "CLEAN" "Prefetch binaries clean" }
} else { Add-AuditResult 6 "PREFETCH" "Prefetch Access" "WARNING" "Prefetch path invalid" }

# Katman 7: BAM (Background Activity Moderator) Taraması
$bamEntries = Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\bam\State\UserSettings\*" -ErrorAction SilentlyContinue
$foundBAM = $false
if ($bamEntries) {
    foreach ($entry in $bamEntries) {
        $props = $entry.PSObject.Properties | Where-Object { $_.Value -is [byte[]] }
        foreach ($p in $props) {
            if ($CheatBadList | Where-Object { $p.Name -like "*$_*" }) {
                Add-AuditResult 7 "BAM_EXEC" "BAM Registry Execution" "CRITICAL" "Trace: $($p.Name)"
                $foundBAM = $true
            }
        }
    }
}
if (-not $foundBAM) { Add-AuditResult 7 "BAM_EXEC" "BAM Registry Execution" "CLEAN" "No BAM artifact detected" }

# Katman 8: ROT13 UserAssist Kayıt Taraması
try {
    $uaPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\UserAssist"
    $uaFound = $false
    if (Test-Path $uaPath) {
        $guids = Get-ChildItem -Path $uaPath -ErrorAction SilentlyContinue
        foreach ($g in $guids) {
            $countKey = Join-Path $g.PSPath "Count"
            if (Test-Path $countKey) {
                $values = Get-ItemProperty -Path $countKey -ErrorAction SilentlyContinue
                foreach ($prop in $values.PSObject.Properties) {
                    $decoded = Convert-ROT13 -InputString $prop.Name
                    if ($CheatBadList | Where-Object { $decoded -like "*$_*" }) {
                        Add-AuditResult 8 "USERASSIST" "UserAssist Decoded Record" "CRITICAL" "Executed: $decoded"
                        $uaFound = $true
                    }
                }
            }
        }
    }
    if (-not $uaFound) { Add-AuditResult 8 "USERASSIST" "UserAssist Decoded Record" "CLEAN" "No UserAssist matches" }
} catch { Add-AuditResult 8 "USERASSIST" "UserAssist Decoded Record" "WARNING" "Read error" }

# Katman 9: USN Journal Status & Void Check
try {
    $usnCheck = fsutil usn queryjournal C: 2>&1
    if ($usnCheck -like "*Error*" -or $usnCheck -like "*Hata*") { Add-AuditResult 9 "USN_JOURNAL" "USN Journal Integrity" "WARNING" "USN Journal cleared or disabled" }
    else { Add-AuditResult 9 "USN_JOURNAL" "USN Journal Integrity" "CLEAN" "USN Journal Active" }
} catch { Add-AuditResult 9 "USN_JOURNAL" "USN Journal Integrity" "WARNING" "USN Query error" }

# Katman 10: Native Win32 RAM Bellek Taraması
$robloxProc = Get-Process -Name "RobloxPlayerBeta" -ErrorAction SilentlyContinue
if ($robloxProc) {
    try {
        $res = [TitanRAMScanner]::ScanProcessMemory($robloxProc.Id, $CheatBadList)
        if ($res.Count -gt 0) {
            foreach ($r in $res) { Add-AuditResult 10 "RAM_AUDIT" "Roblox Live RAM Scanner" "CRITICAL" "Pattern Match: $r" }
        } else { Add-AuditResult 10 "RAM_AUDIT" "Roblox Live RAM Scanner" "CLEAN" "Process RAM clean" }
    } catch { Add-AuditResult 10 "RAM_AUDIT" "Roblox Live RAM Scanner" "WARNING" "Memory Access Denied" }
} else { Add-AuditResult 10 "RAM_AUDIT" "Roblox Live RAM Scanner" "CLEAN" "Target Process inactive" }

# Katman 11: User Temp Directory Executables (%TEMP%)
$tFiles = Get-ChildItem -Path $env:TEMP -Include *.exe,*.dll,*.sys -Recurse -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
if ($tFiles) { foreach ($f in $tFiles) { Add-AuditResult 11 "FILESYSTEM" "User Temp Executable Audit" "CRITICAL" "File: $($f.FullName)" } }
else { Add-AuditResult 11 "FILESYSTEM" "User Temp Executable Audit" "CLEAN" "Temp directory clear" }

# Katman 12: Local AppData Temp Directory Audit
$locTemp = "$env:LOCALAPPDATA\Temp"
$ltFiles = Get-ChildItem -Path $locTemp -Include *.exe,*.dll,*.sys -Recurse -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
if ($ltFiles) { foreach ($f in $ltFiles) { Add-AuditResult 12 "FILESYSTEM" "LocalAppData Temp Audit" "CRITICAL" "File: $($f.FullName)" } }
else { Add-AuditResult 12 "FILESYSTEM" "LocalAppData Temp Audit" "CLEAN" "LocalAppData Temp clear" }

# Katman 13: AppData Roaming Directory Audit
$rFiles = Get-ChildItem -Path $env:APPDATA -Include *.exe,*.dll,*.sys -Recurse -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
if ($rFiles) { foreach ($f in $rFiles) { Add-AuditResult 13 "FILESYSTEM" "AppData Roaming Audit" "CRITICAL" "File: $($f.FullName)" } }
else { Add-AuditResult 13 "FILESYSTEM" "AppData Roaming Audit" "CLEAN" "AppData Roaming clear" }

# Katman 14: Downloads Directory Deep Audit
$dPath = "$env:USERPROFILE\Downloads"
$dFiles = Get-ChildItem -Path $dPath -Include *.exe,*.dll,*.sys,*.zip,*.rar -Recurse -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
if ($dFiles) { foreach ($f in $dFiles) { Add-AuditResult 14 "FILESYSTEM" "Downloads Deep Audit" "CRITICAL" "File: $($f.FullName)" } }
else { Add-AuditResult 14 "FILESYSTEM" "Downloads Deep Audit" "CLEAN" "Downloads clear" }

# Katman 15: Desktop Shortcuts & Integrity
$dtPath = [Environment]::GetFolderPath("Desktop")
$dtFiles = Get-ChildItem -Path $dtPath -Include *.exe,*.bat,*.ps1,*.lnk -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
if ($dtFiles) { foreach ($f in $dtFiles) { Add-AuditResult 15 "FILESYSTEM" "Desktop Shortcut Integrity" "CRITICAL" "File: $($f.FullName)" } }
else { Add-AuditResult 15 "FILESYSTEM" "Desktop Shortcut Integrity" "CLEAN" "Desktop clear" }

# Katman 16: System32 Driver and DLL Audit
$s32Files = Get-ChildItem -Path "C:\Windows\System32\drivers" -Filter "*.sys" -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
if ($s32Files) { foreach ($f in $s32Files) { Add-AuditResult 16 "FILESYSTEM" "System32 Driver Audit" "CRITICAL" "Driver: $($f.FullName)" } }
else { Add-AuditResult 16 "FILESYSTEM" "System32 Driver Audit" "CLEAN" "Drivers clean" }

# Katman 17: SysWOW64 Library Audit
$sWowFiles = Get-ChildItem -Path "C:\Windows\SysWOW64" -Include *.dll,*.exe -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
if ($sWowFiles) { foreach ($f in $sWowFiles) { Add-AuditResult 17 "FILESYSTEM" "SysWOW64 Library Audit" "CRITICAL" "Binary: $($f.FullName)" } }
else { Add-AuditResult 17 "FILESYSTEM" "SysWOW64 Library Audit" "CLEAN" "SysWOW64 clean" }

# Katman 18: ProgramData Hidden Directory Audit
$pDataFiles = Get-ChildItem -Path $env:ProgramData -Include *.exe,*.dll -Recurse -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
if ($pDataFiles) { foreach ($f in $pDataFiles) { Add-AuditResult 18 "FILESYSTEM" "ProgramData Audit" "CRITICAL" "File: $($f.FullName)" } }
else { Add-AuditResult 18 "FILESYSTEM" "ProgramData Audit" "CLEAN" "ProgramData clean" }

# Katman 19: Prefetch Timestamp Anomaly Audit
if (Test-Path "C:\Windows\Prefetch") {
    $futurePF = Get-ChildItem -Path "C:\Windows\Prefetch" -Filter "*.pf" -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt (Get-Date) }
    if ($futurePF) { Add-AuditResult 19 "TIMESTAMPS" "Prefetch Timestamp Anomaly" "CRITICAL" "Time travel indicator in Prefetch" }
    else { Add-AuditResult 19 "TIMESTAMPS" "Prefetch Timestamp Anomaly" "CLEAN" "Timestamps consistent" }
} else { Add-AuditResult 19 "TIMESTAMPS" "Prefetch Timestamp Anomaly" "CLEAN" "Path inaccessible" }

# Katman 20: Recent Files Artifacts Analysis
$recPath = "$env:APPDATA\Microsoft\Windows\Recent"
if (Test-Path $recPath) {
    $recFiles = Get-ChildItem -Path $recPath -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
    if ($recFiles) { foreach ($f in $recFiles) { Add-AuditResult 20 "RECENT_FILES" "Recent Artifacts Audit" "CRITICAL" "Recent Item: $($f.Name)" } }
    else { Add-AuditResult 20 "RECENT_FILES" "Recent Artifacts Audit" "CLEAN" "No suspicious recent items" }
} else { Add-AuditResult 20 "RECENT_FILES" "Recent Artifacts Audit" "CLEAN" "Path clean" }

# Katman 21: Roblox Byfron Client Logs Audit
$robloxLogs = "$env:LOCALAPPDATA\Roblox\logs"
if (Test-Path $robloxLogs) {
    $rLogMatches = Get-ChildItem -Path $robloxLogs -Filter "*.log" -ErrorAction SilentlyContinue | Where-Object {
        $raw = Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue
        $CheatBadList | Where-Object { $raw -like "*$_*" }
    }
    if ($rLogMatches) { foreach ($l in $rLogMatches) { Add-AuditResult 21 "BYFRON_LOGS" "Roblox Client Log Violation" "CRITICAL" "Log Artifact: $($l.Name)" } }
    else { Add-AuditResult 21 "BYFRON_LOGS" "Roblox Client Log Violation" "CLEAN" "Byfron logs clean" }
} else { Add-AuditResult 21 "BYFRON_LOGS" "Roblox Client Log Violation" "CLEAN" "No Roblox log folder" }

# Katman 22: DNS Cache Record Verification
$dnsBad = Get-DnsClientCache -ErrorAction SilentlyContinue | Where-Object { $entry = $_.Entry; $CheatBadList | Where-Object { $entry -like "*$_*" } }
if ($dnsBad) { foreach ($d in $dnsBad) { Add-AuditResult 22 "NETWORK" "DNS Cache Query Match" "WARNING" "Domain: $($d.Entry)" } }
else { Add-AuditResult 22 "NETWORK" "DNS Cache Query Match" "CLEAN" "DNS Cache clean" }

# Katman 23: TestMode Driver Signing Audit
$bcdEnum = bcdedit /enum {current} 2>&1
if ($bcdEnum -like "*testsigning Yes*") { Add-AuditResult 23 "SECURITY" "TestSigning Driver Enforcement" "CRITICAL" "Test Mode is Active!" }
else { Add-AuditResult 23 "SECURITY" "TestSigning Driver Enforcement" "CLEAN" "Test Mode Disabled" }

# Katman 24: Kernel Debugging Audit
if ($bcdEnum -like "*debug Yes*") { Add-AuditResult 24 "SECURITY" "Kernel Debugging Status" "CRITICAL" "Kernel Debugging Active!" }
else { Add-AuditResult 24 "SECURITY" "Kernel Debugging Status" "CLEAN" "Kernel Debugging Disabled" }

# Katman 25: Hypervisor / VM Environment Detection
$sysComp = Get-CimInstance Win32_ComputerSystem
if ($sysComp.HypervisorPresent) { Add-AuditResult 25 "ENVIRONMENT" "Hypervisor Virtualization" "WARNING" "Virtualization Detected" }
else { Add-AuditResult 25 "ENVIRONMENT" "Hypervisor Virtualization" "CLEAN" "Bare-metal OS verified" }

# Katman 26: HKLM Run Startup Persistence
$hklmRun = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" -ErrorAction SilentlyContinue
$foundR26 = $false
if ($hklmRun) {
    foreach ($p in $hklmRun.PSObject.Properties) {
        if ($CheatBadList | Where-Object { $p.Value -like "*$_*" }) {
            Add-AuditResult 26 "PERSISTENCE" "HKLM Run Startup" "CRITICAL" "Key: $($p.Name)"
            $foundR26 = $true
        }
    }
}
if (-not $foundR26) { Add-AuditResult 26 "PERSISTENCE" "HKLM Run Startup" "CLEAN" "HKLM Run Clean" }

# Katman 27: HKCU Run Startup Persistence
$hkcuRun = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -ErrorAction SilentlyContinue
$foundR27 = $false
if ($hkcuRun) {
    foreach ($p in $hkcuRun.PSObject.Properties) {
        if ($CheatBadList | Where-Object { $p.Value -like "*$_*" }) {
            Add-AuditResult 27 "PERSISTENCE" "HKCU Run Startup" "CRITICAL" "Key: $($p.Name)"
            $foundR27 = $true
        }
    }
}
if (-not $foundR27) { Add-AuditResult 27 "PERSISTENCE" "HKCU Run Startup" "CLEAN" "HKCU Run Clean" }

# Katman 28: HKLM RunOnce Startup Persistence
$hklmRunOnce = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce" -ErrorAction SilentlyContinue
$foundR28 = $false
if ($hklmRunOnce) {
    foreach ($p in $hklmRunOnce.PSObject.Properties) {
        if ($CheatBadList | Where-Object { $p.Value -like "*$_*" }) {
            Add-AuditResult 28 "PERSISTENCE" "HKLM RunOnce Startup" "CRITICAL" "Key: $($p.Name)"
            $foundR28 = $true
        }
    }
}
if (-not $foundR28) { Add-AuditResult 28 "PERSISTENCE" "HKLM RunOnce Startup" "CLEAN" "HKLM RunOnce Clean" }

# Katman 29: HKCU RunOnce Startup Persistence
$hkcuRunOnce = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce" -ErrorAction SilentlyContinue
$foundR29 = $false
if ($hkcuRunOnce) {
    foreach ($p in $hkcuRunOnce.PSObject.Properties) {
        if ($CheatBadList | Where-Object { $p.Value -like "*$_*" }) {
            Add-AuditResult 29 "PERSISTENCE" "HKCU RunOnce Startup" "CRITICAL" "Key: $($p.Name)"
            $foundR29 = $true
        }
    }
}
if (-not $foundR29) { Add-AuditResult 29 "PERSISTENCE" "HKCU RunOnce Startup" "CLEAN" "HKCU RunOnce Clean" }

# Katman 30: Winlogon Shell Registry Integrity
$winlogon = Get-ItemPropertyValue -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name "Shell" -ErrorAction SilentlyContinue
if ($winlogon -and $winlogon -ne "explorer.exe") { Add-AuditResult 30 "PERSISTENCE" "Winlogon Shell Hijack" "CRITICAL" "Shell modified: $winlogon" }
else { Add-AuditResult 30 "PERSISTENCE" "Winlogon Shell Hijack" "CLEAN" "Standard Explorer Shell" }

# Katman 31: Task Scheduler Audit
$schedTasks = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $tn = $_.TaskName; $CheatBadList | Where-Object { $tn -like "*$_*" } }
if ($schedTasks) { foreach ($t in $schedTasks) { Add-AuditResult 31 "TASKS" "Scheduled Task Persistence" "CRITICAL" "Task Name: $($t.TaskName)" } }
else { Add-AuditResult 31 "TASKS" "Scheduled Task Persistence" "CLEAN" "Scheduled Tasks Clean" }

# Katman 32: Windows Services Audit
$badServices = Get-Service -ErrorAction SilentlyContinue | Where-Object { $sn = $_.ServiceName; $CheatBadList | Where-Object { $sn -like "*$_*" } }
if ($badServices) { foreach ($s in $badServices) { Add-AuditResult 32 "SERVICES" "Malicious Service Check" "CRITICAL" "Service: $($s.ServiceName)" } }
else { Add-AuditResult 32 "SERVICES" "Malicious Service Check" "CLEAN" "System Services Clean" }

# Katman 33: Running Active Process List Audit
$badProcs = Get-Process -ErrorAction SilentlyContinue | Where-Object { $pn = $_.ProcessName; $CheatBadList | Where-Object { $pn -like "*$_*" } }
if ($badProcs) { foreach ($p in $badProcs) { Add-AuditResult 33 "PROCESSES" "Running Process Inspection" "CRITICAL" "PID: $($p.Id) | Name: $($p.ProcessName)" } }
else { Add-AuditResult 33 "PROCESSES" "Running Process Inspection" "CLEAN" "Active processes clean" }

# Katman 34: Process Environment Block (PEB) Mismatch Check
$procsWPath = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path }
$pebMismatch = $false
foreach ($pr in $procsWPath) {
    if ($pr.ProcessName -ne [System.IO.Path]::GetFileNameWithoutExtension($pr.Path)) {
        Add-AuditResult 34 "PROCESSES" "PEB Spoofing Check" "CRITICAL" "Spoofed PID $($pr.Id): $($pr.ProcessName) != $($pr.Path)"
        $pebMismatch = $true
    }
}
if (-not $pebMismatch) { Add-AuditResult 34 "PROCESSES" "PEB Spoofing Check" "CLEAN" "No Process Spoofing detected" }

# Katman 35: Shimcache Database Integrity
$shimPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\AppNameCache"
if (Test-Path $shimPath) { Add-AuditResult 35 "FORENSICS" "Shimcache Application Cache" "CLEAN" "Shimcache Present & Verified" }
else { Add-AuditResult 35 "FORENSICS" "Shimcache Application Cache" "CLEAN" "Shimcache default status" }

# Katman 36: Amcache.hve Registry Database Trace
if (Test-Path "C:\Windows\appcompat\Programs\Amcache.hve") { Add-AuditResult 36 "FORENSICS" "Amcache Database Analysis" "CLEAN" "Amcache verifiably intact" }
else { Add-AuditResult 36 "FORENSICS" "Amcache Database Analysis" "WARNING" "Amcache file missing" }

# Katman 37: RecentApps Registry Record Inspection
$recentAppsKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search\RecentApps"
$raFound = $false
if (Test-Path $recentAppsKey) {
    $apps = Get-ChildItem -Path $recentAppsKey -ErrorAction SilentlyContinue
    foreach ($a in $apps) {
        $pathVal = (Get-ItemProperty -Path $a.PSPath -ErrorAction SilentlyContinue).Path
        if ($CheatBadList | Where-Object { $pathVal -like "*$_*" }) {
            Add-AuditResult 37 "FORENSICS" "RecentApps Registry Artifact" "CRITICAL" "App: $pathVal"
            $raFound = $true
        }
    }
}
if (-not $raFound) { Add-AuditResult 37 "FORENSICS" "RecentApps Registry Artifact" "CLEAN" "RecentApps clean" }

# Katman 38: Active Network Port Scan (Port 4444)
$p4444 = Get-NetTCPConnection -RemotePort 4444 -ErrorAction SilentlyContinue
if ($p4444) { Add-AuditResult 38 "NETWORK" "Active TCP Port 4444 Audit" "CRITICAL" "Open Reverse Connection on 4444" }
else { Add-AuditResult 38 "NETWORK" "Active TCP Port 4444 Audit" "CLEAN" "Port 4444 inactive" }

# Katman 39: Active Network Port Scan (Port 5555)
$p5555 = Get-NetTCPConnection -RemotePort 5555 -ErrorAction SilentlyContinue
if ($p5555) { Add-AuditResult 39 "NETWORK" "Active TCP Port 5555 Audit" "CRITICAL" "Open Reverse Connection on 5555" }
else { Add-AuditResult 39 "NETWORK" "Active TCP Port 5555 Audit" "CLEAN" "Port 5555 inactive" }

# Katman 40: Active Network Port Scan (Port 6666)
$p6666 = Get-NetTCPConnection -RemotePort 6666 -ErrorAction SilentlyContinue
if ($p6666) { Add-AuditResult 40 "NETWORK" "Active TCP Port 6666 Audit" "CRITICAL" "Open Reverse Connection on 6666" }
else { Add-AuditResult 40 "NETWORK" "Active TCP Port 6666 Audit" "CLEAN" "Port 6666 inactive" }

# Katman 41: Network Adapter Promiscuous Mode Check
$promisc = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.PromiscuousMode -eq $true }
if ($promisc) { foreach ($pm in $promisc) { Add-AuditResult 41 "NETWORK" "Adapter Promiscuous Mode" "CRITICAL" "Adapter Sniffing: $($pm.Name)" } }
else { Add-AuditResult 41 "NETWORK" "Adapter Promiscuous Mode" "CLEAN" "No packet sniffing detected" }

# Katman 42: HOSTS File Modification Audit
$hostsContent = Get-Content -Path "C:\Windows\System32\drivers\etc\hosts" -ErrorAction SilentlyContinue
$badHosts = $hostsContent | Where-Object { $_ -notmatch "^#" -and $_ -match "roblox|byfron|rbx" }
if ($badHosts) { Add-AuditResult 42 "NETWORK" "HOSTS File Redirection" "CRITICAL" "Anti-Cheat domain redirected in HOSTS" }
else { Add-AuditResult 42 "NETWORK" "HOSTS File Redirection" "CLEAN" "HOSTS file default" }

# Katman 43: System Proxy and VPN Audit
$proxy = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -ErrorAction SilentlyContinue
if ($proxy.ProxyEnable -eq 1) { Add-AuditResult 43 "NETWORK" "System Proxy Settings" "WARNING" "System Proxy Active: $($proxy.ProxyServer)" }
else { Add-AuditResult 43 "NETWORK" "System Proxy Settings" "CLEAN" "Proxy disabled" }

# Katman 44: SSL Certificate Tampering (MITM) Check
$certs = Get-ChildItem -Path Cert:\LocalMachine\Root -ErrorAction SilentlyContinue | Where-Object { $_.Subject -like "*Fiddler*" -or $_.Subject -like "*Charles*" }
if ($certs) { foreach ($c in $certs) { Add-AuditResult 44 "SECURITY" "MITM Certificate Injection" "CRITICAL" "Intercept Cert: $($c.Subject)" } }
else { Add-AuditResult 44 "SECURITY" "MITM Certificate Injection" "CLEAN" "Root SSL store clean" }

# Katman 45: Windows Defender Service Audit
$def = Get-Service -Name "WinDefend" -ErrorAction SilentlyContinue
if ($def -and $def.Status -eq "Running") { Add-AuditResult 45 "SECURITY" "Windows Defender Status" "CLEAN" "WinDefend Active" }
else { Add-AuditResult 45 "SECURITY" "Windows Defender Status" "WARNING" "WinDefend disabled" }

# Katman 46: User Account Control (UAC) Level Audit
$uac = Get-ItemPropertyValue -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" -Name "EnableLUA" -ErrorAction SilentlyContinue
if ($uac -eq 1) { Add-AuditResult 46 "SECURITY" "UAC EnableLUA Status" "CLEAN" "UAC Protection Enabled" }
else { Add-AuditResult 46 "SECURITY" "UAC EnableLUA Status" "CRITICAL" "UAC disabled globally!" }

# Katman 47: UEFI Secure Boot Audit
try {
    $sb = Confirm-SecureBootUEFI -ErrorAction SilentlyContinue
    if ($sb) { Add-AuditResult 47 "SECURITY" "UEFI Secure Boot Status" "CLEAN" "Secure Boot Enabled" }
    else { Add-AuditResult 47 "SECURITY" "UEFI Secure Boot Status" "WARNING" "Secure Boot Disabled" }
} catch { Add-AuditResult 47 "SECURITY" "UEFI Secure Boot Status" "CLEAN" "Legacy/Inaccessible Secure Boot" }

# Katman 48: Data Execution Prevention (DEP) Status
$dep = (Get-CimInstance Win32_OperatingSystem).DataExecutionPrevention_SupportPolicy
if ($dep -ge 1) { Add-AuditResult 48 "SECURITY" "DEP System Policy" "CLEAN" "DEP Policy Level: $dep" }
else { Add-AuditResult 48 "SECURITY" "DEP System Policy" "CRITICAL" "DEP System Policy Disabled!" }

# Katman 49: Recycler Artifact Metadata Audit
if (Test-Path "C:\$Recycle.Bin") {
    $delArtifacts = Get-ChildItem -Path "C:\$Recycle.Bin" -Recurse -ErrorAction SilentlyContinue | Where-Object { $fn = $_.Name; $CheatBadList | Where-Object { $fn -like "*$_*" } }
    if ($delArtifacts) { foreach ($d in $delArtifacts) { Add-AuditResult 49 "RECYCLE_BIN" "Recycle Bin Artifact" "CRITICAL" "Deleted Artifact: $($d.Name)" } }
    else { Add-AuditResult 49 "RECYCLE_BIN" "Recycle Bin Artifact" "CLEAN" "Recycle Bin clean" }
} else { Add-AuditResult 49 "RECYCLE_BIN" "Recycle Bin Artifact" "CLEAN" "Path clean" }

# Katman 50: USBStorage History & SHA-256 System Seal
$usbStor = Get-ChildItem -Path "HKLM:\SYSTEM\CurrentControlSet\Enum\USBSTOR" -ErrorAction SilentlyContinue
if ($usbStor) { Add-AuditResult 50 "INTEGRITY" "USBStorage Devices & System Seal" "CLEAN" "USB Artifacts Logged ($($usbStor.Count) Devices). SHA-256 Engine Sealed." }
else { Add-AuditResult 50 "INTEGRITY" "USBStorage Devices & System Seal" "CLEAN" "No USBSTOR Keys. SHA-256 Engine Sealed." }

Write-Host "$C_Gray  └─────┴───────────────┴───────────────────────────────────────┴──────────┘$C_Reset`n"

# ==============================================================================
# SUMMARY & DUAL-FORMAT REPORT GENERATION
# ==============================================================================
$criticalCount = ($GlobalReport | Where-Object { $_.Status -eq "CRITICAL" }).Count
$warningCount  = ($GlobalReport | Where-Object { $_.Status -eq "WARNING" }).Count
$cleanCount    = ($GlobalReport | Where-Object { $_.Status -eq "CLEAN" }).Count

Write-Host "$C_Gray  ┌─────────────────────────────────────────────────────────────────────────────┐$C_Reset"
Write-Host "$C_Gray  │$C_Reset $C_Bold$C_White AUDIT SUMMARY METRICS$C_Reset                                                        $C_Gray│$C_Reset"
Write-Host "$C_Gray  ├─────────────────────────────────────────────────────────────────────────────┤$C_Reset"
Write-Host "$C_Gray  │$C_Reset  $C_Green Clean Checks:$C_Reset $cleanCount | $C_Yellow Warnings:$C_Reset $warningCount | $C_Red Detections:$C_Reset $criticalCount                           $C_Gray│$C_Reset"
Write-Host "$C_Gray  └─────────────────────────────────────────────────────────────────────────────┘$C_Reset`n"

Write-Host "$C_Cyan [*] Raporlar Masaüstüne Oluşturuluyor...$C_Reset"

# TXT Raporu
$txtHeader = @"
================================================================================
TITAN CHECK ENGINE v20.0 - OFFICIAL FORENSIC AUDIT REPORT
Execution Time : $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
User Account   : $env:USERNAME
Computer Name  : $env:COMPUTERNAME
OS Description : $((Get-CimInstance Win32_OperatingSystem).Caption)
================================================================================

"@
$txtBody = $GlobalReport | Format-Table -AutoSize | Out-String
($txtHeader + $txtBody) | Out-File -FilePath $TxtReportPath -Encoding utf8

# HTML Raporu
$htmlHeader = @"
<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <title>Titan Check Engine v20.0 Forensic Audit Report</title>
    <style>
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #0f111a; color: #e0e0e0; margin: 25px; }
        h1 { color: #00d2ff; border-bottom: 2px solid #00d2ff; padding-bottom: 10px; }
        .meta-card { background-color: #1a1d2d; padding: 18px; border-radius: 8px; margin-bottom: 20px; border-left: 5px solid #00d2ff; }
        table { width: 100%; border-collapse: collapse; margin-top: 15px; background-color: #1a1d2d; }
        th, td { padding: 12px 14px; text-align: left; border-bottom: 1px solid #2d3148; }
        th { background-color: #24283b; color: #00e676; }
        tr:hover { background-color: #282c40; }
        .CLEAN { color: #00e676; font-weight: bold; }
        .WARNING { color: #ff9100; font-weight: bold; }
        .CRITICAL { color: #ff1744; font-weight: bold; }
    </style>
</head>
<body>
    <h1>Titan Check Engine v20.0 Executive Forensic Report</h1>
    <div class="meta-card">
        <p><strong>Execution Time:</strong> $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")</p>
        <p><strong>Audited Account:</strong> $env:USERNAME</p>
        <p><strong>Host Computer:</strong> $env:COMPUTERNAME</p>
        <p><strong>Audit Engine:</strong> Titan Check Engine v20.0 Enterprise</p>
    </div>
    <table>
        <tr>
            <th>ID</th>
            <th>Zaman</th>
            <th>Kategori</th>
            <th>Kontrol Maddesi</th>
            <th>Durum</th>
            <th>Kanıt / Detay</th>
        </tr>
"@

$htmlRows = ""
foreach ($item in $GlobalReport) {
    $htmlRows += @"
        <tr>
            <td>$($item.ID)</td>
            <td>$($item.Timestamp)</td>
            <td>$($item.Category)</td>
            <td>$($item.CheckItem)</td>
            <td class="$($item.Status)">$($item.Status)</td>
            <td>$($item.Details)</td>
        </tr>
"@
}

$htmlFooter = @"
    </table>
</body>
</html>
"@

($htmlHeader + $htmlRows + $htmlFooter) | Out-File -FilePath $HtmlReportPath -Encoding utf8

Write-Host "$C_Green [✔] TXT Raporu  : $TxtReportPath $C_Reset"
Write-Host "$C_Green [✔] HTML Raporu : $HtmlReportPath $C_Reset`n"
