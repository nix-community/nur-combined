# Provisions a Windows guest for the Windows-on-ZFS boot test, run at first
# logon by the answer file (see autounattend.xml).
#
# Two stages, because Windows Setup must see only the Windows disk: the pool
# disk is attached for the second boot, and the test would otherwise trip over
# Setup taking the second disk as DiskID 0.
#
#   stage1  copy the tools off the removable disk and register stage2 as a
#           RunOnce entry, then shut down;
#   stage2  (next boot, pool disk attached)
#     1. install the VC++ runtime, then OpenZFS on Windows (the OpenZFS
#        installer needs the runtime and dies without it);
#     2. make the pool on partition 2 of the second disk, and an *encrypted*
#        dataset tank/win on it (passphrase from a file, so nothing has to be
#        typed into the guest);
#     3. copy the installed Windows tree onto that dataset;
#     4. replace the copied SYSTEM hive with a consistent `reg save` copy and
#        import the OpenZFS service into it as a boot-start driver, which is
#        what makes the pool readable once the kernel owns the machine;
#     5. set bootfs, unmount and export the pool, then shut the guest down.
#
# Progress goes to COM1, because the host reads the serial log while the guest
# runs.  The same lines are kept in C:\zfs\provision.log for later inspection.

param([string]$Stage = 'stage1')

$ErrorActionPreference = 'Continue'
$passphrase = 'correct horse battery staple'
# The script is copied here in stage1, so stage2 does not need the tools disk.
$self = 'C:\zfs\provision.ps1'

function Say($message) {
    $line = "[zfs-provision] $message"
    # Writing to COM1 through PowerShell's Add-Content on a DOS device name is
    # unreliable, so go through cmd.exe's redirection, which is what firmware
    # and boot loaders expect.  The log file is the authoritative record.
    try {
        $port = New-Object System.IO.Ports.SerialPort 'COM1', 9600, 'None', 8, 'One'
        $port.Open()
        $port.WriteLine($line)
        $port.Close()
    } catch {
        try { & cmd /c "echo $line > COM1" 2>$null } catch { }
    }
    try { Add-Content -Path 'C:\zfs\provision.log' -Value $line } catch { }
    Write-Host $line
}

function Run($exe, [string[]]$arguments) {
    $p = Start-Process -FilePath $exe -ArgumentList $arguments -Wait -PassThru -NoNewWindow
    return $p.ExitCode
}

function Find-Tools {
    foreach ($letter in 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L') {
        if (Test-Path "${letter}:\zfs\provision.ps1") { return "${letter}:" }
    }
    return $null
}

if ($Stage -eq 'stage1') {
    New-Item -ItemType Directory -Force -Path 'C:\zfs' | Out-Null
    $tools = Find-Tools
    if (-not $tools) {
        Say 'stage1 FAILED: no tools disk found'
        shutdown /s /t 5
        exit 1
    }
    Copy-Item "$tools\zfs\*" 'C:\zfs\' -Force
    Say "stage1: tools copied from $tools"
    # stage2 runs at the next logon, when the pool disk is attached.  A file in
    # the all-users Startup folder persists across Setup's registry resets,
    # unlike an HKLM\Run value written during FirstLogonCommands.
    $startup = 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\Startup\zfs-provision.cmd'
    $cmd = "@echo off`r`npowershell -NoProfile -ExecutionPolicy Bypass -File $self stage2`r`n"
    try {
        New-Item -ItemType Directory -Force -Path (Split-Path $startup) | Out-Null
        Set-Content -Path $startup -Value $cmd -Encoding ascii -Force
        Say "stage1: startup file written: $(Test-Path $startup)"
    } catch {
        Say "stage1: startup file FAILED: $_"
    }
    Say 'stage1 done'
    Copy-Item 'C:\zfs\provision.log' '\\?\C:\zfs\stage1.log' -Force
    shutdown /s /t 10
    exit 0
}

# ---- stage2 ----------------------------------------------------------------

# Guard: only run when the pool disk is attached and not already done.
for ($i = 0; $i -lt 15; $i++) {
    if ((Get-Disk | Measure-Object).Count -ge 2) { break }
    Start-Sleep 2
}
if ((Get-Disk | Measure-Object).Count -lt 2) { exit 0 }
if (Test-Path 'C:\zfs\PROVISION.done') { exit 0 }
trap { Say "stage2 TRAP: $_"; shutdown /s /t 5; exit 1 }

Set-Content -Path 'C:\zfs\pass.txt' -Value $passphrase -NoNewline -Encoding ascii

# The pool disk is disk 1 (the Windows disk is disk 0); wait for it.
for ($i = 0; $i -lt 60; $i++) {
    if ((Get-Disk | Measure-Object).Count -ge 2) { break }
    Start-Sleep 2
}
Say "stage2: disks $((Get-Disk | ForEach-Object { $_.Number }) -join ',')"

# The installer puts its tools here; no PATH edit is needed for the test.
$zpool = 'C:\Program Files\OpenZFS On Windows\zpool.exe'
$zfs = 'C:\Program Files\OpenZFS On Windows\zfs.exe'

# Skip the installers when a working driver is already present (a resumed
# run after an earlier stage failed).  Re-running the installer over a loaded
# driver breaks it.
$driverOk = $false
if (Test-Path $zpool) {
    & $zpool status 2>&1 | Out-Null
    $driverOk = ($LASTEXITCODE -eq 0)
}
if ($driverOk) {
    Say 'OpenZFS already installed and working'
} else {
    $vc = 'C:\zfs\vc_redist.x64.exe'
    if (Test-Path $vc) {
        Say "vc_redist rc $(Run $vc @('/install', '/quiet', '/norestart'))"
    } else {
        Say 'FAILED: no vc_redist.x64.exe'
    }

    $zfsSetup = 'C:\zfs\OpenZFSOnWindows.exe'
    $setupProc = Start-Process -FilePath $zfsSetup -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/LOG=C:\zfs\openzfs-install.log') -PassThru -NoNewWindow
    $setupFinished = $setupProc.WaitForExit(300000)
    if (-not $setupFinished) {
        try { $setupProc.Kill() } catch { }
        Say 'openzfs installer timed out (killed)'
    } else {
        $setupProc.Refresh()
        Say "openzfs installer rc $($setupProc.ExitCode)"
    }
}

if (-not (Test-Path $zpool)) {
    Say 'FAILED: OpenZFS is not installed'
    shutdown /s /t 5
    exit 1
}
for ($i = 0; $i -lt 30; $i++) {
    $status = & $zpool status 2>&1 | Out-String
    if ($status -notmatch 'no pools available|no such pool|cannot open') { break }
    Start-Sleep 2
}

# 2. The pool.  The ESP at the start of the pool disk is left untouched.
& $zpool destroy -f tank 2>$null
Say "zpool create rc $((Run $zpool @('create', '-f', '-o', 'ashift=12', '-O', 'compression=lz4', '-O', 'atime=off', 'tank', 'Harddisk1Partition2')) -join ' ')"
Say (& $zpool status 2>&1 | Out-String)

& $zfs create -o encryption=on -o keyformat=passphrase -o keylocation=file:///C:/zfs/pass.txt -o mountpoint=/win tank/win 2> C:\zfs\zfs-create.err | Out-Null
Say "zfs create rc $LASTEXITCODE"
if (Test-Path 'C:\zfs\zfs-create.err') { Say (Get-Content 'C:\zfs\zfs-create.err' -Raw) }
Say (& $zfs list 2>&1 | Out-String)
Say (& $zfs get -H -o property,value encryption,keyformat tank/win 2>&1 | Out-String)

# 3. Wait for the pool's volume letter, then copy the Windows tree.  The
#    dataset is /win below the pool root, and the pool root takes the first
#    free letter.  Probe the drive roots directly: Win32_Volume does not
#    always report the ZFS volume.
# Make sure the child is actually mounted.
& $zfs mount tank/win 2>&1 | Out-Null
$target = $null
$letters = 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z'
for ($i = 0; $i -lt 12 -and -not $target; $i++) {
    foreach ($letter in $letters) {
        if (Test-Path "${letter}:\win") {
            $target = "${letter}:\win"
            break
        }
    }
    if (-not $target) { Start-Sleep 5 }
}
if (-not $target) {
    Say 'FAILED: the pool volume never appeared'
    Say "drives: $((Get-PSDrive -PSProvider FileSystem | ForEach-Object { "$($_.Name)=$($_.Root)" }) -join ' ')"
    Say "volumes: $((Get-CimInstance Win32_Volume | ForEach-Object { "$($_.DriveLetter)|$($_.Label)|$($_.FileSystem)" }) -join ' ')"
    Say "zfs list: $(& $zfs list -o name,mountpoint,mounted 2>&1 | Out-String)"
    Say "zfs get: $(& $zfs get mountpoint,mounted tank/win 2>&1 | Out-String)"
    foreach ($letter in $letters) {
        if (Test-Path "${letter}:\") {
            Say "dir ${letter}: $((Get-ChildItem "${letter}:\" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) -join ',')"
        }
    }
    shutdown /s /t 5
    exit 1
}
Say "dataset is at $target"

# xcopy, not robocopy: robocopy fails on the dataset with "Access is denied",
# and xcopy with /C walks past the Defender directories that deny access.
$exclude = 'C:\zfs\exclude.txt'
@('pagefile.sys', 'swapfile.sys', 'hiberfil.sys', 'DumpStack.log', 'C:\zfs', 'System32\config') |
    Set-Content -Path $exclude -Encoding ascii
Say "C root: $((Get-ChildItem 'C:\' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) -join ', ')"
Say 'xcopy individual directories start'
$dirs = @('Windows\System32', 'Windows\Boot', 'Users', 'Program Files', 'Program Files (x86)', 'ProgramData', 'PerfLogs', 'inetpub')
foreach ($d in $dirs) {
    if (Test-Path "C:\$d") {
        New-Item -ItemType Directory -Force -Path "$target\$d" | Out-Null
        $xc = "xcopy `"C:\$d\*`" `"$target\$d\`" /E /I /H /K /Y /Q /C /EXCLUDE:$exclude"
        Say $xc
        cmd /c "$xc > C:\zfs\xcopy-$d.log 2>&1"
        Say "rc for $d = $LASTEXITCODE"
    }
}
# root-level files only
# The config hive is locked on the live system; use the saved copy.
if (Test-Path "$target\Windows\System32") {
    New-Item -ItemType Directory -Force -Path "$target\Windows\System32\config" | Out-Null
    if (Test-Path 'C:\zfs\SYSTEM.hive') {
        Copy-Item 'C:\zfs\SYSTEM.hive' "$target\Windows\System32\config\SYSTEM" -Force
        Say 'copied saved SYSTEM hive'
    }
}
Say 'xcopy root files'
cmd /c "xcopy C:\* $target\ /H /K /Y /Q /C /EXCLUDE:$exclude > C:\zfs\xcopy-root.log 2>&1"
Say "root rc = $LASTEXITCODE"
Say "target top: $((Get-ChildItem -Path $target -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) -join ', ')"
Say "System32 exists: $(Test-Path "$target\Windows\System32")"
Say "tree files: $((Get-ChildItem -Path "$target\Windows\System32" -ErrorAction SilentlyContinue | Measure-Object).Count) in System32"

# 4. A consistent hive, and the boot-start driver in it.
Say "reg save rc $((Run 'C:\Windows\System32\reg.exe' @('save', 'HKLM\SYSTEM', 'C:\zfs\SYSTEM.hive', '/y')) -join ' ')"
Copy-Item 'C:\zfs\SYSTEM.hive' "$target\Windows\System32\config\SYSTEM" -Force
Say "hive copied: $((Get-Item "$target\Windows\System32\config\SYSTEM").Length) bytes"

Say "reg load rc $((Run 'C:\Windows\System32\reg.exe' @('load', 'HKLM\OFF', "$target\Windows\System32\config\SYSTEM")) -join ' ')"
$svc = 'HKLM\OFF\ControlSet001\Services\OpenZFS'
Say "reg copy rc $((Run 'C:\Windows\System32\reg.exe' @('copy', 'HKLM\SYSTEM\CurrentControlSet\Services\OpenZFS', $svc, '/s', '/f')) -join ' ')"
Say "reg Start rc $((Run 'C:\Windows\System32\reg.exe' @('add', $svc, '/v', 'Start', '/t', 'REG_DWORD', '/d', '0', '/f')) -join ' ')"
Say "reg Type rc $((Run 'C:\Windows\System32\reg.exe' @('add', $svc, '/v', 'Type', '/t', 'REG_DWORD', '/d', '1', '/f')) -join ' ')"
Say "reg Group rc $((Run 'C:\Windows\System32\reg.exe' @('add', $svc, '/v', 'Group', '/t', 'REG_SZ', '/d', 'Boot Bus Extender', '/f')) -join ' ')"
Say "reg ImagePath rc $((Run 'C:\Windows\System32\reg.exe' @('add', $svc, '/v', 'ImagePath', '/t', 'REG_EXPAND_SZ', '/d', 'System32\drivers\OpenZFS.sys', '/f')) -join ' ')"
Say "reg zfs_boot_import rc $((Run 'C:\Windows\System32\reg.exe' @('add', "$svc\Parameters", '/v', 'zfs_boot_import', '/t', 'REG_QWORD', '/d', '2', '/f')) -join ' ')"
Say "read back: $(& 'C:\Windows\System32\reg.exe' query $svc 2>&1 | Out-String)"
Say "read back import: $(& 'C:\Windows\System32\reg.exe' query "$svc\Parameters" 2>&1 | Out-String)"
Say "reg unload rc $((Run 'C:\Windows\System32\reg.exe' @('unload', 'HKLM\OFF')) -join ' ')"

# 5. Hand the pool over to the EFI reader.
Say "zpool set bootfs rc $((Run $zpool @('set', 'bootfs=tank/win', 'tank')) -join ' ')"
Say "zfs umount rc $((Run $zfs @('umount', 'tank/win')) -join ' ')"
Say "zpool export rc $((Run $zpool @('export', '-f', 'tank')) -join ' ')"

Say 'PROVISION done'
Set-Content -Path 'C:\zfs\PROVISION.done' -Value 'done' -NoNewline
Remove-Item 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\Startup\zfs-provision.cmd' -Force -ErrorAction SilentlyContinue
shutdown /s /t 20
