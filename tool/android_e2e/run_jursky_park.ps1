param(
    [string]$DeviceId,
    [string]$PackageId = 'com.github.dcaldr.denik_zza',
    [string]$TestTarget = 'integration_test/tests/protected/jursky_park_e2e_test.dart',
    [switch]$KeepFixtures
)

$ErrorActionPreference = 'Stop'
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$fixtureRoot = Join-Path $repoRoot 'integration_test\infrastructure\data\fixtures'
$fixtures = @(
    '1.pdf',
    '2.pdf',
    'vysoká-široká.pdf',
    '4.pdf',
    '6-siroka.pdf',
    'IMG_20260509_172808_066.webp',
    'Projekt - Drawing 12107600539814452944.png',
    'IMG_20140826_115125.jpg'
)

function Invoke-Adb {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)
    & adb @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "adb failed: adb $($Arguments -join ' ')"
    }
}

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    throw 'adb is required. Start an Android emulator or connect a device first.'
}

if ([string]::IsNullOrWhiteSpace($DeviceId)) {
    $devices = @(adb devices | Select-String "\sdevice$")
    if ($devices.Count -ne 1) {
        throw 'Pass -DeviceId explicitly when zero or multiple Android devices are connected.'
    }
    $DeviceId = ($devices[0].Line -split '\s+')[0]
}

Invoke-Adb @('-s', $DeviceId, 'wait-for-device')
$state = (& adb '-s' $DeviceId 'get-state').Trim()
if ($state -ne 'device') {
    throw "Android device '$DeviceId' is not ready (state: $state)."
}

foreach ($fixture in $fixtures) {
    $localPath = Join-Path $fixtureRoot $fixture
    if (-not (Test-Path -LiteralPath $localPath -PathType Leaf)) {
        throw "Missing Jurassic fixture: $localPath"
    }
}

& flutter build apk --debug
if ($LASTEXITCODE -ne 0) {
    throw "Flutter debug APK build failed with exit code $LASTEXITCODE."
}

$apkPath = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-debug.apk'
Invoke-Adb @('-s', $DeviceId, 'install', '-r', $apkPath)

$tempRoot = '/data/local/tmp/denik_zza_e2e_fixtures'
Invoke-Adb @('-s', $DeviceId, 'shell', 'rm', '-rf', $tempRoot)
Invoke-Adb @('-s', $DeviceId, 'shell', 'mkdir', '-p', $tempRoot)
Invoke-Adb @('-s', $DeviceId, 'shell', 'chmod', '777', $tempRoot)
Invoke-Adb @('-s', $DeviceId, 'shell', 'run-as', $PackageId, 'mkdir', '-p', 'app_flutter/fixtures')
Invoke-Adb @('-s', $DeviceId, 'shell', 'run-as', $PackageId, 'rm', '-rf', 'test_outputs/screenshots')
Invoke-Adb @('-s', $DeviceId, 'shell', 'run-as', $PackageId, 'rm', '-rf', 'app_flutter/test_outputs/screenshots')

try {
    foreach ($fixture in $fixtures) {
        $localPath = Join-Path $fixtureRoot $fixture
        $remotePath = "$tempRoot/$fixture"
        Invoke-Adb @('-s', $DeviceId, 'push', $localPath, $remotePath)
        Invoke-Adb @('-s', $DeviceId, 'shell', "chmod 666 '$remotePath'")
        Invoke-Adb @(
            '-s',
            $DeviceId,
            'shell',
            "run-as $PackageId cp '$remotePath' 'app_flutter/fixtures/$fixture'"
        )

        $localHash = (Get-FileHash -LiteralPath $localPath -Algorithm SHA256).Hash.ToLowerInvariant()
        $remoteHash = (& adb '-s' $DeviceId 'shell' "run-as $PackageId sha256sum 'app_flutter/fixtures/$fixture'").Trim().Split(' ')[0].ToLowerInvariant()
        if ($localHash -ne $remoteHash) {
            throw "Fixture hash mismatch for '$fixture': local=$localHash device=$remoteHash"
        }
    }

    # Ensure device sandbox screenshot directory is clean before test run
    Invoke-Adb @('-s', $DeviceId, 'shell', "run-as $PackageId sh -c 'rm -rf app_flutter/test_outputs/screenshots test_outputs/screenshots'")

    & flutter test $TestTarget '-d' $DeviceId '--no-uninstall'
    if ($LASTEXITCODE -ne 0) {
        throw "Flutter integration test failed with exit code $LASTEXITCODE."
    }
}
finally {
    try {
        $hasScreenshots = ((& adb '-s' $DeviceId 'shell' "run-as $PackageId sh -c 'if [ -d test_outputs/screenshots ]; then echo root; elif [ -d app_flutter/test_outputs/screenshots ]; then echo app_flutter; fi'") -join '').Trim()
        $hostAndroidDir = Join-Path $repoRoot 'test_outputs\screenshots\android\jursky_park'
        if (Test-Path $hostAndroidDir) {
            $historyBase = Join-Path $repoRoot 'test_outputs\screenshots\history'
            if (-not (Test-Path $historyBase)) {
                New-Item -ItemType Directory -Path $historyBase -Force | Out-Null
            }
            $timestamp = (Get-Date -Format "yyyy-MM-ddTHH-mm-ss-ffffff")
            $targetArchive = Join-Path $historyBase "${timestamp}_android_jursky_park"
            Move-Item -Path $hostAndroidDir -Destination $targetArchive -Force -ErrorAction SilentlyContinue
            Write-Host "Archived previous Android screenshots to: $targetArchive"
        }

        if ($hasScreenshots -eq 'root') {
            Write-Host 'Extracting screenshots from Android sandbox to host...'
            & cmd.exe /c "cd /d `"$repoRoot`" && adb -s $DeviceId exec-out run-as $PackageId tar -cf - test_outputs/screenshots | tar -xf -"
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Screenshot extraction via tar returned exit code $LASTEXITCODE."
            } else {
                Write-Host 'Screenshots successfully extracted to host test_outputs/screenshots/.'
            }
        } elseif ($hasScreenshots -eq 'app_flutter') {
            Write-Host 'Extracting screenshots from Android sandbox (app_flutter) to host...'
            & cmd.exe /c "cd /d `"$repoRoot`" && adb -s $DeviceId exec-out run-as $PackageId sh -c `"cd app_flutter && tar -cf - test_outputs/screenshots`" | tar -xf -"
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Screenshot extraction via tar returned exit code $LASTEXITCODE."
            } else {
                Write-Host 'Screenshots successfully extracted to host test_outputs/screenshots/.'
            }
        }

        # Automatically regenerate comparison gallery on the host
        $galleryScript = Join-Path $repoRoot 'tool\gen_gallery.dart'
        if (Test-Path $galleryScript) {
            Write-Host 'Regenerating gallery.html...'
            & dart run $galleryScript
        }
    } catch {
        Write-Warning "Screenshot extraction failed: $($_.Exception.Message)"
    }

    try {
        Invoke-Adb @('-s', $DeviceId, 'shell', 'rm', '-rf', $tempRoot)
        if (-not $KeepFixtures) {
            Invoke-Adb @('-s', $DeviceId, 'shell', "run-as $PackageId sh -c 'rm -rf app_flutter/fixtures'")
        }
    } catch {
        Write-Warning "Fixture cleanup failed after the test: $($_.Exception.Message)"
    }
}
