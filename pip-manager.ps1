# ============================================================
#  Pip Manager (pure ASCII, portable / customizable path)
#  1 Install  2 List  3 Uninstall  4 Locations
#  5 Toggle auto-activate  6 Environment  7 Set path  8 Config
#  9 Reset  10 Fix PyCharm  0 Exit
# ============================================================

# ---------- Defaults & config file ----------
$DefaultVenvDir = "E:\Pipwarehouse\venv"

# Robust script/exe directory resolution
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot }
             elseif ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path }
             else { $PWD.Path }
$ConfigPath = Join-Path $ScriptDir "pip-manager.config.json"

$BasePackages = @('pip','setuptools','wheel','distribute','pkg-resources')
$MarkerStart  = "# >>> pip auto-activate >>>"
$MarkerEnd    = "# <<< pip auto-activate <<<"

# ---------- Path state ----------
$VenvDir     = ""
$ActivatePs1 = ""
$VenvPython  = ""
$VenvPip     = ""
$VenvSite    = ""

function Set-VenvPaths($dir) {
    $script:VenvDir     = $dir
    $script:ActivatePs1 = Join-Path $dir "Scripts\Activate.ps1"
    $script:VenvPython  = Join-Path $dir "Scripts\python.exe"
    $script:VenvPip     = Join-Path $dir "Scripts\pip.exe"
    $script:VenvSite    = Join-Path $dir "Lib\site-packages"
}

function Load-Config {
    if (-not $ConfigPath -or -not (Test-Path $ConfigPath)) { return $null }
    try { return (Get-Content $ConfigPath -Raw | ConvertFrom-Json) } catch { return $null }
}

function Save-Config {
    $obj = [PSCustomObject]@{ VenvDir = $script:VenvDir }
    $obj | ConvertTo-Json | Set-Content -Path $ConfigPath -Encoding UTF8
}

$cfg = Load-Config
$startDir = if ($cfg -and $cfg.VenvDir) { $cfg.VenvDir } else { $DefaultVenvDir }
Set-VenvPaths $startDir

# ---------- Helper ----------
function Test-VenvReady { $ActivatePs1 -and (Test-Path $ActivatePs1) }
function Get-ProfilePath {
    if ($PROFILE) { return $PROFILE }
    return Join-Path $env:USERPROFILE "Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1"
}
function Get-ProfileLines {
    $p = Get-ProfilePath
    if ($p -and (Test-Path $p)) { Get-Content $p } else { @() }
}
function Test-AutoEnabled { (Get-ProfileLines) -contains $MarkerStart }
function Get-AutoActivatePath {
    foreach ($l in (Get-ProfileLines)) {
        if ($l -match '\. "?(.+\\Scripts\\Activate\.ps1)"?') { return $matches[1] }
    }
    return ""
}
function Test-Back($s) {
    if ($null -eq $s) { return $false }
    $t = $s.Trim().ToLower()
    return ($t -eq '0' -or $t -eq 'q' -or $t -eq 'back' -or $t -eq 'exit')
}
function Get-DirSizeMB($path) {
    if (-not (Test-Path $path)) { return 0 }
    $sum = (Get-ChildItem $path -Recurse -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    if (-not $sum) { return 0 }
    return [math]::Round($sum / 1MB, 1)
}
function Get-PackageList($envChoice) {
    if ($envChoice -eq 'A' -or $envChoice -eq 'a') {
        if (-not (Test-VenvReady)) { return @() }
        $raw = & $VenvPip list --format=json 2>$null
    } else {
        $raw = pip list --format=json 2>$null
    }
    $text = ($raw -join "`n")
    if ([string]::IsNullOrWhiteSpace($text)) { return @() }
    try { return @($text | ConvertFrom-Json) } catch { return @() }
}
function Get-PkgLocation($envChoice, $name) {
    if ($envChoice -eq 'A' -or $envChoice -eq 'a') { return $VenvSite }
    $out = pip show $name 2>$null
    $line = $out | Where-Object { $_ -match '^Location:' } | Select-Object -First 1
    if ($line) { return ($line -replace '^Location:\s*', '') }
    return "(not installed)"
}
function Ensure-Venv {
    if (Test-VenvReady) { return $true }
    Write-Host "Repo venv not found: $VenvDir" -ForegroundColor Yellow
    $a = Read-Host "Create it now? (Y/N, 0 = back)"
    if (Test-Back $a) { return $false }
    if ($a -eq 'Y' -or $a -eq 'y') {
        python -m venv $VenvDir
        if (Test-VenvReady) { Write-Host "Created." -ForegroundColor Green; return $true }
    }
    Write-Host "Not created, cannot continue." -ForegroundColor Red
    return $false
}
function Pick-FolderDialog {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Select or create the repo venv folder"
    $dlg.ShowNewFolderButton = $true
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { return $dlg.SelectedPath }
    return $null
}

# ---------- 7: Set / change repo path ----------
function Set-RepoPath {
    Write-Host "`nCurrent repo venv: $script:VenvDir"
    Write-Host "A folder picker window will open. Cancel it to go back." -ForegroundColor Yellow
    $dir = Pick-FolderDialog
    if (-not $dir) { Write-Host "Cancelled." -ForegroundColor Yellow; return }
    $dirNorm = $dir.TrimEnd('\'); $scriptNorm = $ScriptDir.TrimEnd('\')
    if ($dirNorm -ieq $scriptNorm) {
        Write-Host "`nWarning: this is the program's own folder. Use a separate empty folder." -ForegroundColor Red
        $ok = Read-Host "Use this folder anyway? (Y/N, 0 = back)"
        if (Test-Back $ok) { return }
        if ($ok -ne 'Y' -and $ok -ne 'y') { return }
    }
    Set-VenvPaths $dir
    Save-Config
    Write-Host "Path saved: $script:VenvDir" -ForegroundColor Green
    if (-not (Test-VenvReady)) {
        Write-Host "`nThis folder has no venv yet: $dir" -ForegroundColor Yellow
        $a = Read-Host "Create a new venv here now? (Y/N, 0 = back)"
        if (Test-Back $a) { return }
        if ($a -eq 'Y' -or $a -eq 'y') {
            python -m venv $script:VenvDir
            if (Test-VenvReady) { Write-Host "Created." -ForegroundColor Green }
            else { Write-Host "Create failed." -ForegroundColor Red }
        }
    }
}

# ---------- Auto-activate ----------
function Enable-Auto {
    if (-not (Ensure-Venv)) { return }
    if (Test-AutoEnabled) { Disable-Auto -Silent }
    $profilePath = Get-ProfilePath
    if (-not (Test-Path $profilePath)) { New-Item -ItemType File -Path $profilePath -Force | Out-Null }
    Add-Content -Path $profilePath -Value @($MarkerStart, ". `"$ActivatePs1`"", $MarkerEnd)
    Write-Host "ON: new PowerShell windows will activate $script:VenvDir" -ForegroundColor Green
}
function Disable-Auto {
    param([switch]$Silent)
    $profilePath = Get-ProfilePath
    if (-not (Test-Path $profilePath)) { return }
    $lines = Get-ProfileLines
    if ($lines -notcontains $MarkerStart) { return }
    $out = @(); $skip = $false
    foreach ($l in $lines) {
        if ($l -eq $MarkerStart) { $skip = $true; continue }
        if ($l -eq $MarkerEnd)   { $skip = $false; continue }
        if (-not $skip) { $out += $l }
    }
    Set-Content -Path $profilePath -Value $out
    if ($env:VIRTUAL_ENV) { deactivate }
    if (-not $Silent) { Write-Host "OFF: back to global Python." -ForegroundColor Green }
}

function Toggle-Auto {
    Write-Host "`n--- Auto-activate switch ---" -ForegroundColor Cyan
    Write-Host "Current state: $(if (Test-AutoEnabled) {'ON'} else {'OFF'})"
    Write-Host "A. Turn ON`nB. Turn OFF`n0. Back"
    $r = Read-Host "Choose A / B"
    if (Test-Back $r) { return }
    if ($r -eq 'A' -or $r -eq 'a') { Enable-Auto }
    elseif ($r -eq 'B' -or $r -eq 'b') { Disable-Auto }
}

function Show-AutoConfig {
    Write-Host "`n===== Auto-activate Configuration =====" -ForegroundColor Cyan
    Write-Host "State: $(if (Test-AutoEnabled) {'ON'} else {'OFF'})"
    Write-Host "Profile: $(Get-ProfilePath)"
    Write-Host "Config: $ConfigPath"
    Write-Host "Repo venv: $VenvDir (Exists: $(Test-VenvReady))"
}

# ---------- 10: Auto-fix PyCharm Project (Robust) ----------
function PyCharm-Integration {
    Write-Host "`n===== Auto-fix PyCharm Project =====" -ForegroundColor Cyan
    Write-Host "IMPORTANT: Make sure PyCharm is completely CLOSED!" -ForegroundColor Red
    Write-Host ""
    
    $projPath = Read-Host "Enter your PyCharm project folder path (e.g. E:\python\ai应用)  (0 = back)"
    if (Test-Back $projPath) { return }
    if ([string]::IsNullOrWhiteSpace($projPath)) { 
        $projPath = Split-Path -Parent $ScriptDir
        Write-Host "Using default parent folder: $projPath" -ForegroundColor Cyan
    }
    
    if (-not (Test-Path $projPath)) {
        Write-Host "Path not found: $projPath" -ForegroundColor Red
        return
    }
    
    $ideaDir = Join-Path $projPath ".idea"
    if (-not (Test-Path $ideaDir)) {
        Write-Host "Not a PyCharm project (.idea folder not found): $projPath" -ForegroundColor Yellow
        return
    }

    if (-not (Test-VenvReady)) {
        Write-Host "Error: Venv is not ready at $VenvDir. Please create it first." -ForegroundColor Red
        return
    }

    # Backup .idea
    $backupDir = Join-Path $projPath ".idea_backup"
    if (Test-Path $backupDir) { Remove-Item $backupDir -Recurse -Force -ErrorAction SilentlyContinue }
    Copy-Item -Path $ideaDir -Destination $backupDir -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Backed up .idea to .idea_backup" -ForegroundColor Gray

    $pythonExe = $VenvPython
    $replaced = $false

    # 1. Update misc.xml (Ensure both name and type are set correctly)
    $miscXml = Join-Path $ideaDir "misc.xml"
    if (-not (Test-Path $miscXml)) {
        $miscContent = @"
<?xml version="1.0" encoding="UTF-8"?>
<project version="4">
  <component name="ProjectRootManager" version="2" project-jdk-name="$pythonExe" project-jdk-type="Python SDK" />
</project>
"@
        Set-Content -Path $miscXml -Value $miscContent -Encoding UTF8
        Write-Host "Created: misc.xml" -ForegroundColor Green
        $replaced = $true
    } else {
        $content = Get-Content $miscXml -Raw
        # Clean and rebuild ProjectRootManager node to guarantee correctness
        $newContent = $content -replace 'project-jdk-name="[^"]*"', "project-jdk-name=`"$pythonExe`""
        if ($newContent -match 'project-jdk-type="[^"]*"') {
            $newContent = $newContent -replace 'project-jdk-type="[^"]*"', 'project-jdk-type="Python SDK"'
        } else {
            $newContent = $newContent -replace 'project-jdk-name="[^"]*"', "project-jdk-name=`"$pythonExe`" project-jdk-type=`"Python SDK`""
        }
        if ($content -ne $newContent) {
            Set-Content -Path $miscXml -Value $newContent -Encoding UTF8
            Write-Host "Updated: misc.xml" -ForegroundColor Green
            $replaced = $true
        }
    }

    # 2. Update .iml files (Fully replace Jdk entry)
    $imlFiles = Get-ChildItem -Path $ideaDir -Filter "*.iml" -File
    foreach ($file in $imlFiles) {
        $content = Get-Content $file.FullName -Raw
        $newContent = $content
        
        # Replace existing jdk or inheritedJdk entry
        if ($newContent -match '<orderEntry type="(jdk|inheritedJdk)"[^>]*/>') {
            $newContent = $newContent -replace '<orderEntry type="(jdk|inheritedJdk)"[^>]*/>', "<orderEntry type=`"jdk`" jdkName=`"$pythonExe`" jdkType=`"Python SDK`" />"
        } else {
            # Inject if completely missing
            $inject = "<orderEntry type=`"jdk`" jdkName=`"$pythonExe`" jdkType=`"Python SDK`" />"
            if ($newContent -match '<orderEntry type="sourceFolder"') {
                $newContent = $newContent -replace '(<orderEntry type="sourceFolder")', "$inject`n    `$1"
            } elseif ($newContent -match '<module [^>]*>') {
                $newContent = $newContent -replace '(<module [^>]*>)', "`$1`n    $inject"
            }
        }
        
        if ($content -ne $newContent) {
            Set-Content -Path $file.FullName -Value $newContent -Encoding UTF8
            Write-Host "Updated: $($file.Name)" -ForegroundColor Green
            $replaced = $true
        }
    }

    # 3. Cleanup workspace.xml (Remove invalid SDK_HOME cache)
    $workspaceXml = Join-Path $ideaDir "workspace.xml"
    if (Test-Path $workspaceXml) {
        $wsContent = Get-Content $workspaceXml -Raw
        $wsNew = $wsContent -replace '<option name="SDK_HOME" value="[^"]*" />', "<option name=`"SDK_HOME`" value=`"$pythonExe`" />"
        if ($wsContent -ne $wsNew) {
            Set-Content -Path $workspaceXml -Value $wsNew -Encoding UTF8
            Write-Host "Updated: workspace.xml" -ForegroundColor Green
            $replaced = $true
        }
    }

    if ($replaced) {
        Write-Host "`nSuccess! PyCharm config updated." -ForegroundColor Green
        Write-Host "If PyCharm still prompts for an interpreter when opening, don't worry!" -ForegroundColor Yellow
        Write-Host "Just manually select 'Existing environment' ONCE, and it will permanently remember:" -ForegroundColor Yellow
        Write-Host "  $pythonExe" -ForegroundColor Cyan
    } else {
        Write-Host "`nNo changes made. The project may already be configured." -ForegroundColor Yellow
    }
}

# ---------- 9: Reset ----------
function Reset-Initial {
    Write-Host "`n--- Restore to initial setup ---" -ForegroundColor Cyan
    Write-Host "A. Off auto-activate only`nB. Off + delete config file`nC. Full reset (delete venv)`n0. Back"
    $r = Read-Host "Choose A / B / C"
    if (Test-Back $r) { return }
    $oldDir = $script:VenvDir
    Disable-Auto
    if ($r -eq 'B' -or $r -eq 'b' -or $r -eq 'C' -or $r -eq 'c') {
        if (Test-Path $ConfigPath) { Remove-Item $ConfigPath -Force }
        Set-VenvPaths $DefaultVenvDir
    }
    if ($r -eq 'C' -or $r -eq 'c') {
        $confirm = Read-Host "Delete the whole venv folder? Confirm? (Y/N)"
        if ($confirm -eq 'Y' -or $confirm -eq 'y') {
            if (Test-Path $oldDir) { Remove-Item $oldDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
    Write-Host "Done." -ForegroundColor Green
}

# ---------- 1: Install ----------
function Install-Package {
    Write-Host "`n--- Install target ---" -ForegroundColor Cyan
    Write-Host "A. Repo venv`nB. Custom folder`n0. Back"
    $loc = Read-Host "Choose A / B"
    if (Test-Back $loc) { return }
    $pkg = Read-Host "Package name(s) (0 = back)"
    if (Test-Back $pkg -or [string]::IsNullOrWhiteSpace($pkg)) { return }

    if ($loc -eq 'A' -or $loc -eq 'a') {
        if (-not (Ensure-Venv)) { return }
        Write-Host "Installing into repo venv..." -ForegroundColor Cyan
        & $VenvPip install $pkg.Split()
    } elseif ($loc -eq 'B' -or $loc -eq 'b') {
        $dir = Read-Host "Target folder path (0 = back)"
        if (Test-Back $dir -or [string]::IsNullOrWhiteSpace($dir)) { return }
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Write-Host "Installing into $dir ..." -ForegroundColor Cyan
        pip install --target=$dir $pkg.Split()
        Write-Host "Tip: add sys.path.append(`"$dir`") in your code." -ForegroundColor Yellow
    }
}

# ---------- 2: List ----------
function Show-GroupedFromJson($raw) {
    $text = ($raw -join "`n")
    if ([string]::IsNullOrWhiteSpace($text)) { Write-Host "No packages."; return }
    $pkgs = $text | ConvertFrom-Json
    $base  = $pkgs | Where-Object { $BasePackages -contains $_.name }
    $third = $pkgs | Where-Object { $BasePackages -notcontains $_.name }
    Write-Host "`n[Base / official]" -ForegroundColor Yellow
    if ($base) { $base | Format-Table name, version -AutoSize | Out-String | Write-Host } else { Write-Host "(none)" }
    Write-Host "`n[Third-party]" -ForegroundColor Green
    if ($third) { $third | Format-Table name, version -AutoSize | Out-String | Write-Host } else { Write-Host "(none)" }
}

function List-Packages {
    do {
        Write-Host "`n--- List packages ---" -ForegroundColor Cyan
        Write-Host "A. Repo venv`nB. Global Python`nC. Target folder`n0. Back"
        $loc = Read-Host "Choose A / B / C"
        if (Test-Back $loc) { return }
        if ($loc -eq 'A' -or $loc -eq 'a') {
            if (-not (Test-VenvReady)) { Write-Host "Repo venv not found." -ForegroundColor Red; continue }
            Show-GroupedFromJson (& $VenvPip list --format=json 2>$null)
        } elseif ($loc -eq 'B' -or $loc -eq 'b') {
            Show-GroupedFromJson (pip list --format=json 2>$null)
        } elseif ($loc -eq 'C' -or $loc -eq 'c') {
            $dir = Read-Host "Target folder path (0 = back)"
            if (Test-Back $dir -or -not (Test-Path $dir)) { continue }
            $names = Get-ChildItem $dir -Directory -Filter "*.dist-info" | ForEach-Object { ($_.Name -replace '-\d+.*\.dist-info$', '') } | Sort-Object -Unique
            $base  = $names | Where-Object { $BasePackages -contains $_ }
            $third = $names | Where-Object { $BasePackages -notcontains $_ }
            Write-Host "`n[Base]" -ForegroundColor Yellow; if ($base) { $base | ForEach-Object { Write-Host "  $_" } } else { Write-Host "(none)" }
            Write-Host "`n[Third-party]" -ForegroundColor Green; if ($third) { $third | ForEach-Object { Write-Host "  $_" } } else { Write-Host "(none)" }
        }
    } while ($true)
}

# ---------- 3: Uninstall ----------
function Uninstall-Package {
    do {
        Write-Host "`n--- Uninstall from ---" -ForegroundColor Cyan
        Write-Host "A. Repo venv`nB. Global Python`n0. Back"
        $loc = Read-Host "Choose A / B"
        if (Test-Back $loc) { return }
        if ($loc -ne 'A' -and $loc -ne 'a' -and $loc -ne 'B' -and $loc -ne 'b') { continue }

        $pkgs = Get-PackageList $loc
        if ($pkgs.Count -eq 0) { Write-Host "No packages found." -ForegroundColor Yellow; continue }
        $third = @($pkgs | Where-Object { $BasePackages -notcontains $_.name })
        
        for ($i = 0; $i -lt $third.Count; $i++) {
            Write-Host ("  {0}. {1}  {2}" -f ($i + 1), $third[$i].name, $third[$i].version)
        }
        Write-Host "  all. All third-party packages"
        
        $sel = Read-Host "Enter number, package name, or 'all' (0 = back)"
        if (Test-Back $sel -or [string]::IsNullOrWhiteSpace($sel)) { continue }
        
        if ($sel.ToLower() -eq 'all') {
            $names = @($third | ForEach-Object { $_.name })
            if ($loc -eq 'A' -or $loc -eq 'a') { & $VenvPip uninstall -y $names } else { pip uninstall -y $names }
        } else {
            $pkgName = $sel
            $n = 0
            if ([int]::TryParse($sel, [ref]$n) -and $n -ge 1 -and $n -le $third.Count) { $pkgName = $third[$n - 1].name }
            if ($loc -eq 'A' -or $loc -eq 'a') { & $VenvPip uninstall -y $pkgName } else { pip uninstall -y $pkgName }
        }
    } while ($true)
}

# ---------- 4: Locations ----------
function Show-Location {
    do {
        Write-Host "`n--- Show locations ---" -ForegroundColor Cyan
        Write-Host "A. Repo venv`nB. Global Python`n0. Back"
        $loc = Read-Host "Choose A / B"
        if (Test-Back $loc) { return }
        $pkgs = Get-PackageList $loc
        $third = @($pkgs | Where-Object { $BasePackages -notcontains $_.name })
        if ($third.Count -eq 0) { Write-Host "No third-party packages."; continue }
        foreach ($p in $third) {
            Write-Host ("  {0} -> {1}" -f $p.name, (Get-PkgLocation $loc $p.name))
        }
    } while ($true)
}

# ---------- 6: Environment ----------
function Show-Environment {
    Write-Host "`n===== Environment =====" -ForegroundColor Cyan
    if ($env:VIRTUAL_ENV) { Write-Host "Active venv: $env:VIRTUAL_ENV" -ForegroundColor Green }
    else { Write-Host "Global Python (no venv active)" -ForegroundColor Yellow }
    Write-Host "`n[Repo venv]"
    Write-Host "Path: $VenvDir"
    Write-Host "Status: $(if (Test-VenvReady) {'Created'} else {'Not Created'})"
    if (Test-VenvReady) {
        & $VenvPython --version
        Write-Host "Size: $(Get-DirSizeMB $VenvSite) MB"
    }
    Write-Host "`n[Auto-activate]"
    Write-Host "State: $(if (Test-AutoEnabled) {'ON'} else {'OFF'})"
    Write-Host "Profile: $(Get-ProfilePath)"
}

# ---------- Main menu ----------
do {
    Clear-Host
    $globalRun = if ($env:VIRTUAL_ENV) {'OFF'} else {'ON'}
    Write-Host "===== Pip Manager =====" -ForegroundColor Cyan
    Write-Host "Repo venv : $VenvDir"
    Write-Host "Env       : $(if ($env:VIRTUAL_ENV) {'venv'} else {'global'})  |  Auto-run : $(if (Test-AutoEnabled) {'ON'} else {'OFF'})"
    Write-Host ""
    Write-Host "1. Install package"
    Write-Host "2. List installed packages"
    Write-Host "3. Uninstall a package"
    Write-Host "4. Show package locations"
    Write-Host "5. Toggle auto-activate (ON / OFF)"
    Write-Host "6. Show current environment"
    Write-Host "7. Set / change repo venv path"
    Write-Host "8. View auto-activate configuration"
    Write-Host "9. Reset to initial setup"
    Write-Host "10. Auto-fix PyCharm project (BETA)" -ForegroundColor Yellow
    Write-Host "0. Exit"
    Write-Host ""
    $choice = Read-Host "Enter number"

    switch ($choice) {
        "1" { Install-Package;    Read-Host "`nPress Enter to return" }
        "2" { List-Packages;      Read-Host "`nPress Enter to return" }
        "3" { Uninstall-Package;  Read-Host "`nPress Enter to return" }
        "4" { Show-Location;      Read-Host "`nPress Enter to return" }
        "5" { Toggle-Auto;        Read-Host "`nPress Enter to return" }
        "6" { Show-Environment;   Read-Host "`nPress Enter to return" }
        "7" { Set-RepoPath;       Read-Host "`nPress Enter to return" }
        "8" { Show-AutoConfig;    Read-Host "`nPress Enter to return" }
        "9" { Reset-Initial;      Read-Host "`nPress Enter to return" }
        "10" { PyCharm-Integration; Read-Host "`nPress Enter to return" }
        "0" { break }
        default { Write-Host "Invalid number."; Read-Host "`nPress Enter" }
    }
} while ($choice -ne "0")