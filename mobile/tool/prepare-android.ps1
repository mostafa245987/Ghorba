# Prepare the Android project without changing machine-wide desktop settings.
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $first = & flutter pub get 2>&1
    if ($LASTEXITCODE -ne 0) {
        if (($first | Out-String) -notmatch 'Building with plugins requires symlink support') {
            $first | Write-Output
            throw 'Flutter package resolution failed.'
        }
        Write-Warning 'Windows desktop plugin links are unavailable. Retrying Android registration.'
        & flutter pub get
        if ($LASTEXITCODE -ne 0) { throw 'Package resolution failed. Check Flutter and Windows symlink support.' }
    }
    $file = 'android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java'
    if (!(Test-Path -LiteralPath $file) -or !(Select-String -LiteralPath $file -Pattern 'FlutterSecureStoragePlugin' -Quiet)) {
        throw 'Android secure storage is not registered. Do not build with --no-pub.'
    }
    Write-Output 'Android secure storage is registered.'
} finally {
    Pop-Location
}
