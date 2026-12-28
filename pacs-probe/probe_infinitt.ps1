# Read-only inventory of the INFINITT client: which ways exist to get many images out at once?
# Never writes to INFINITT folders, never patches, never sends data. Report goes to .\out\ (git-ignored).
param(
    # The viewer folder carries a version suffix on some PCs (e.g. C:\INFINITT30115).
    [string]$RootPattern = 'C:\INFINITT*',
    [string[]]$Roots = @(@(Get-ChildItem -Path $RootPattern -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) + 'C:\ProgramData\infstarter'),
    [string]$OutDir = (Join-Path $PSScriptRoot 'out'),
    [int]$RecentMinutes = 15
)
$ErrorActionPreference = 'Continue'
$report = New-Object System.Collections.Generic.List[string]
function Add-Line([string]$s) { $report.Add($s) }
function Add-Head([string]$s) { $report.Add(''); $report.Add("===== $s ====="); Write-Host "檢查中：$s" }

# Chart / accession numbers may appear in paths and settings: mask any run of 7+ digits.
function Hide-Id([string]$s) { return ([regex]::Replace($s, '\d{7,}', '<ID>')) }

function Read-Shared([string]$path) {
    # The PACS keeps its files open, so share everything.
    $fs = New-Object IO.FileStream($path, 'Open', 'Read', 'ReadWrite,Delete')
    try {
        $buf = New-Object byte[] $fs.Length
        $off = 0
        while ($off -lt $buf.Length) {
            $n = $fs.Read($buf, $off, $buf.Length - $off)
            if ($n -le 0) { break }
            $off += $n
        }
        return , $buf
    } finally { $fs.Dispose() }
}

function Get-PeInfo([byte[]]$b) {
    # Minimal PE parser: bitness, .NET flag, export names.
    $r = [pscustomobject]@{ Bits = 0; DotNet = $false; Exports = @() }
    if ($b.Length -lt 256 -or $b[0] -ne 0x4D -or $b[1] -ne 0x5A) { return $r }
    $pe = [BitConverter]::ToInt32($b, 0x3C)
    if ($pe -le 0 -or $pe + 264 -gt $b.Length -or [BitConverter]::ToUInt32($b, $pe) -ne 0x4550) { return $r }
    $nSec = [BitConverter]::ToUInt16($b, $pe + 6)
    $optSize = [BitConverter]::ToUInt16($b, $pe + 20)
    $opt = $pe + 24
    $is64 = [BitConverter]::ToUInt16($b, $opt) -eq 0x20B
    $r.Bits = if ($is64) { 64 } else { 32 }
    $dir = $opt + $(if ($is64) { 112 } else { 96 })
    $sections = @(for ($i = 0; $i -lt $nSec; $i++) {
        $s = $opt + $optSize + 40 * $i
        [pscustomobject]@{ VA = [BitConverter]::ToUInt32($b, $s + 12); Raw = [BitConverter]::ToUInt32($b, $s + 20)
            Size = [Math]::Max([BitConverter]::ToUInt32($b, $s + 8), [BitConverter]::ToUInt32($b, $s + 16)) }
    })
    $toOffset = {
        param($rva)
        foreach ($s in $sections) { if ($rva -ge $s.VA -and $rva -lt $s.VA + $s.Size) { return [int64]($rva - $s.VA + $s.Raw) } }
        return -1
    }
    $r.DotNet = [BitConverter]::ToUInt32($b, $dir + 14 * 8) -ne 0
    $expRva = [BitConverter]::ToUInt32($b, $dir)
    if ($expRva -eq 0) { return $r }
    $e = & $toOffset $expRva
    if ($e -lt 0) { return $r }
    $count = [BitConverter]::ToUInt32($b, $e + 24)
    $names = & $toOffset ([BitConverter]::ToUInt32($b, $e + 32))
    if ($names -lt 0) { return $r }
    $r.Exports = @(for ($i = 0; $i -lt $count; $i++) {
        $o = & $toOffset ([BitConverter]::ToUInt32($b, $names + 4 * $i))
        if ($o -lt 0) { continue }
        $end = [Array]::IndexOf($b, [byte]0, [int]$o)
        [Text.Encoding]::ASCII.GetString($b, $o, $end - $o)
    })
    return $r
}

$keywords = 'copy|clipbo|export|saveas|save as|jpe?g|\.bmp|\.png|wado|dicomweb|qido|c-?move|c-?get|複製|匯出|儲存|另存|剪貼|전체|복사|내보내기'

Add-Line "INFINITT 唯讀檢查 $(Get-Date -Format 'yyyy-MM-dd HH:mm')  PowerShell $($PSVersionTable.PSVersion)"
$existing = @($Roots | Where-Object { Test-Path -LiteralPath $_ })
Add-Line ('存在的資料夾：' + $(if ($existing) { $existing -join ', ' } else { '無' }))

Add-Head '1. 程式檔與 DLL 匯出函式'
$files = @($existing | ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -File -ErrorAction SilentlyContinue } |
    Where-Object { $_.Extension -match '^\.(exe|dll|ocx|tlb)$' })
$i = 0
foreach ($f in $files) {
    $i++
    Write-Progress -Activity '讀取程式檔' -Status $f.Name -PercentComplete (100 * $i / $files.Count)
    try {
        $pe = Get-PeInfo (Read-Shared $f.FullName)
        $v = $f.VersionInfo
        Add-Line ("{0} | {1}-bit{2} | v{3} | {4} | exports={5}" -f $f.FullName, $pe.Bits, $(if ($pe.DotNet) { ' .NET' }), $v.FileVersion, $v.FileDescription, $pe.Exports.Count)
        $pe.Exports | Where-Object { $_ -match "$keywords|image|capture|DllRegisterServer" } | Select-Object -First 40 | ForEach-Object { Add-Line "    export: $_" }
    } catch { Add-Line "$($f.FullName) | 無法讀取：$($_.Exception.Message)" }
}
Write-Progress -Activity '讀取程式檔' -Completed

Add-Head '2. 主程式內的相關文字（選單、功能名稱）'
foreach ($f in $files | Where-Object { $_.Name -match '^(G3PACS|G3Viewer|G3Worklist)' }) {
    try {
        $b = Read-Shared $f.FullName
        $found = New-Object System.Collections.Generic.HashSet[string]
        $texts = @([Text.Encoding]::Unicode.GetString($b), [Text.Encoding]::Unicode.GetString($b, 1, $b.Length - 1), [Text.Encoding]::GetEncoding(28591).GetString($b))
        foreach ($t in $texts) {
            foreach ($m in [regex]::Matches($t, '[\x20-\x7E\u3000-\u9FFF\uAC00-\uD7A3]{4,160}')) {
                if ($m.Value -match $keywords -and $m.Value -notmatch 'CStringT|copyright') { [void]$found.Add($m.Value.Trim()) }
            }
        }
        Add-Line "[$($f.Name)] $($found.Count) 筆"
        $found | Sort-Object | Select-Object -First 300 | ForEach-Object { Add-Line "    $(Hide-Id $_)" }
    } catch { Add-Line "$($f.Name) 無法讀取：$($_.Exception.Message)" }
}

Add-Head '3. COM 元件與網址協定（可被其他程式呼叫的入口）'
foreach ($base in 'HKLM:\SOFTWARE\Classes\CLSID', 'HKLM:\SOFTWARE\Classes\WOW6432Node\CLSID', 'HKCU:\SOFTWARE\Classes\CLSID') {
    Get-ChildItem $base -ErrorAction SilentlyContinue | ForEach-Object {
        foreach ($kind in 'InprocServer32', 'LocalServer32') {
            $k = $_.OpenSubKey($kind)
            if ($k) {
                $path = [string]$k.GetValue('')
                if ($path -match 'infinitt|infstarter') {
                    $p = $_.OpenSubKey('ProgID')
                    Add-Line ("COM {0} | {1} | {2} | {3}" -f $_.PSChildName, $kind, $(if ($p) { $p.GetValue('') }), $path)
                }
            }
        }
    }
}
foreach ($base in 'HKLM:\SOFTWARE\Classes', 'HKCU:\SOFTWARE\Classes') {
    Get-ChildItem $base -ErrorAction SilentlyContinue | Where-Object { $_.GetValueNames() -contains 'URL Protocol' } | ForEach-Object {
        $c = $_.OpenSubKey('shell\open\command')
        if ($c -and [string]$c.GetValue('') -match 'infinitt|infstarter') { Add-Line "網址協定 $($_.PSChildName):// -> $($c.GetValue(''))" }
    }
}

Add-Head '4. 設定檔（只列相關項目，帳密已遮蔽）'
$existing | ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -File -ErrorAction SilentlyContinue } |
    Where-Object { $_.Extension -match '^\.(ini|cfg|config)$' } | ForEach-Object {
    $name = $_.FullName
    try {
        $hits = [Text.Encoding]::Default.GetString((Read-Shared $name)) -split "`r?`n" |
            Where-Object { $_ -match 'cache|path|dir|port|aet|server|url|http|export|copy|capture|clip|shortcut|hotkey|interface' }
        if ($hits) {
            Add-Line "[$name]"
            foreach ($h in $hits | Select-Object -First 80) {
                if ($h -match 'pass|pwd|lpw|user|login|\blid\b|token|secret|key\s*=') { $h = ($h -split '=', 2)[0] + '=<已遮蔽>' }
                Add-Line "    $(Hide-Id $h)"
            }
        }
    } catch { Add-Line "$name 無法讀取" }
}

Add-Head "5. 最近 $RecentMinutes 分鐘新增的暫存檔（判斷影像是否落地在本機）"
$since = (Get-Date).AddMinutes(-$RecentMinutes)
$userDirs = @($env:LOCALAPPDATA, $env:APPDATA, 'C:\ProgramData') | ForEach-Object { Get-ChildItem -LiteralPath $_ -Directory -ErrorAction SilentlyContinue } |
    Where-Object { $_.Name -match '^inf' } | ForEach-Object { $_.FullName }
$scan = @($existing) + @($env:TEMP) + @($userDirs) | Where-Object { $_ } | Select-Object -Unique
# G3PACS.exe creates these itself; CustomExport.ini [CUSTOM_EXPORT] PATH stores the viewer's export folder.
@($existing) + @($userDirs) | Where-Object { $_ } | ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -ErrorAction SilentlyContinue } |
    Where-Object { $_.Name -match '^(SAVED IMAGES|Cache|CustomExport\.ini|OutputOption\.ini|DEVICE_LASTUSED\.INI)$' } | ForEach-Object { Add-Line "重點位置：$(Hide-Id $_.FullName)" }
$recent = @($scan | ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -File -ErrorAction SilentlyContinue } |
    Where-Object { $_.LastWriteTime -gt $since -and $_.Length -gt 5KB } | Sort-Object FullName -Unique)
$recent | Group-Object DirectoryName, Extension | Sort-Object Count -Descending | Select-Object -First 60 | ForEach-Object {
    $first = $_.Group[0]
    $kind = ''
    try {
        $b = Read-Shared $first.FullName
        if ($b.Length -gt 132 -and [Text.Encoding]::ASCII.GetString($b, 128, 4) -eq 'DICM') { $kind = 'DICOM' }
        elseif ($b[0] -eq 0xFF -and $b[1] -eq 0xD8) { $kind = 'JPEG' }
        elseif ($b[0] -eq 0x89 -and $b[1] -eq 0x50) { $kind = 'PNG' }
        elseif ($b[0] -eq 0x42 -and $b[1] -eq 0x4D) { $kind = 'BMP' }
    } catch { $kind = '使用中' }
    # Counts and types only: file names may carry patient identifiers.
    Add-Line ("{0} 個 *{1} | 約 {2:N0} KB | {3} | {4}" -f $_.Count, $first.Extension, ($first.Length / 1KB), $kind, (Hide-Id $first.DirectoryName))
}

Add-Head '6. PACS 程式的連線（判斷走 HTTP 或 DICOM）'
$pacsProcs = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^G3' -or $_.Path -match '\\INFINITT' })
if (-not $pacsProcs) { Add-Line '找不到執行中的 PACS，請先開啟 PACS 再重跑' }
$pacsProcs | ForEach-Object {
    $proc = $_
    Get-NetTCPConnection -OwningProcess $proc.Id -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -gt 0 } |
        ForEach-Object { "$($proc.ProcessName) -> $($_.RemoteAddress):$($_.RemotePort) $($_.State)" } | Sort-Object -Unique | ForEach-Object { Add-Line $_ }
}

Add-Head '7. 剪貼簿格式（請先在 PACS 選多張影像按 Ctrl+C）'
Add-Type -AssemblyName System.Windows.Forms
try {
    # GetDataObject retries internally while another program holds the clipboard.
    $data = [Windows.Forms.Clipboard]::GetDataObject()
    if ($data) {
        Add-Line ('格式：' + ($data.GetFormats($false) -join ', '))
        if ([Windows.Forms.Clipboard]::ContainsImage()) { $im = [Windows.Forms.Clipboard]::GetImage(); Add-Line "影像尺寸：$($im.Width) x $($im.Height)" }
        if ([Windows.Forms.Clipboard]::ContainsFileDropList()) { Add-Line "檔案數：$([Windows.Forms.Clipboard]::GetFileDropList().Count)" }
    } else { Add-Line '剪貼簿是空的' }
} catch { Add-Line '剪貼簿被其他程式占用，無法讀取，請重跑一次' }

[void](New-Item -ItemType Directory -Force -Path $OutDir)
$out = Join-Path $OutDir ("probe_{0}.txt" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
[IO.File]::WriteAllLines($out, $report, (New-Object Text.UTF8Encoding $true))
Write-Host "`n完成，報告：$out" -ForegroundColor Green
