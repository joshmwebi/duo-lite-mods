# Build the patched melonds-nano (ARMv8.0, Duo Lite) and hot-swap it on the device.
#   .\deploy.ps1            build, push, bind-mount, restart the running game (autosave -> auto-resume)
#   .\deploy.ps1 -NoRestart build and push only (takes effect next launch)
#   .\deploy.ps1 -Revert    unmount the patched binary (back to stock GammaOS)
param([switch]$NoRestart, [switch]$Revert)
$ErrorActionPreference = 'Stop'
$Root  = $PSScriptRoot
$Nano  = Join-Path $Root 'melonds-nano'
$Build = Join-Path $Nano '.build\build-armv80'
$Bin   = '/system/bin/melonds-nano-armv80'
$Tmp   = '/data/local/tmp/melonds-nano-armv80'

function Restart-Game {
    $running = "$(adb shell 'pgrep -f \"[m]elonds-nano --session\"')".Trim()
    if (-not $running) { Write-Host 'No game running; the new build loads on next launch.'; return }
    Write-Host 'Stopping the game (SIGTERM -> autosave)...'
    adb shell "kill -TERM $running"
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 250
        if (-not "$(adb shell 'pgrep -f \"[m]elonds-nano --session\"')".Trim()) { break }
    }
    Start-Sleep -Milliseconds 1500
    Write-Host 'Relaunching (auto-resumes from the autosave)...'
    adb shell 'setprop sys.gammaos.melonds_nano.start 1'
}

if ($Revert) {
    adb shell "umount -l $Bin"
    Write-Host 'Reverted to the stock binary.'
    Restart-Game
    return
}

# core/ -> the generated source tree CMake compiles (tools/source-tree.sh does the same)
python -I -c @"
import os, shutil, filecmp, sys
src, dst = sys.argv[1], sys.argv[2]
for root, _, files in os.walk(src):
    for f in files:
        sp = os.path.join(root, f); dp = os.path.join(dst, os.path.relpath(sp, src))
        if not os.path.exists(dp) or not filecmp.cmp(sp, dp, shallow=False):
            os.makedirs(os.path.dirname(dp), exist_ok=True); shutil.copy2(sp, dp); print('synced', os.path.relpath(sp, src))
"@ (Join-Path $Nano 'core') (Join-Path $Nano '.build\src')
if ($LASTEXITCODE -ne 0) { throw 'sync failed' }

& (Join-Path $Root '.toolchain\ninja.exe') -C $Build melonds-nano
if ($LASTEXITCODE -ne 0) { throw 'build failed' }

adb push (Join-Path $Build 'melonds-nano') "$Tmp.new" | Out-Host
adb shell "chmod 0755 $Tmp.new; chcon u:object_r:system_file:s0 $Tmp.new; umount -l $Bin 2>/dev/null; mv -f $Tmp.new $Tmp; mount -o bind $Tmp $Bin; ls -laZ $Bin"
if (-not $NoRestart) { Restart-Game }
