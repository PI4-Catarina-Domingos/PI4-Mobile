[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('local', 'staging', 'production')]
    [string] $Environment
)

$ErrorActionPreference = 'Stop'
$Environment = $Environment.ToLowerInvariant()
$api = switch ($Environment) {
    'local' { 'http://10.0.2.2:8000/api/v1' }
    'staging' { $env:PI4_STAGING_API_BASE_URL }
    'production' { $env:PI4_PRODUCTION_API_BASE_URL }
}
$mode = if ($Environment -eq 'local') { 'debug' } else { 'release' }
if ($env:PI4_TEST_PACKAGE -eq '1') {
    throw 'PI4_TEST_PACKAGE is reserved for Android acceptance tests.'
}
if ($mode -eq 'release') {
    if ($api -cnotmatch '^https://(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}/api/v1/?$' -or
        $api -match '\.(test|invalid|example|localhost)/' -or
        $api -match '^https://(.*\.)?example\.(com|net|org)/') {
        throw 'Configure the approved HTTPS API URL ending in /api/v1 for this environment.'
    }
    if ($env:PI4_STAGING_API_BASE_URL -and $env:PI4_PRODUCTION_API_BASE_URL -and
        $env:PI4_STAGING_API_BASE_URL.TrimEnd('/') -eq $env:PI4_PRODUCTION_API_BASE_URL.TrimEnd('/')) {
        throw 'Staging and production must have separate hosts.'
    }
    $keys = Join-Path $PSScriptRoot '../android/key.properties'
    if (!(Test-Path -LiteralPath $keys -PathType Leaf) -or
        !(Select-String -LiteralPath $keys -Pattern '^\s*storeFile\s*=\s*\S' -Quiet)) {
        throw 'Configure the protected release signing file before building.'
    }
}

Push-Location -LiteralPath (Join-Path $PSScriptRoot '..')
try {
    flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Dependency restore failed.' }
    $lockHash = (Get-FileHash -LiteralPath 'pubspec.lock' -Algorithm SHA256).Hash
    # Release builds must regenerate the Android plugin registrant without dev plugins.
    $pubMode = if ($mode -eq 'release') { '--pub' } else { '--no-pub' }
    $dest = "build/pi4/$Environment"
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    foreach ($flavor in @('colaborador', 'clinica')) {
        flutter build apk "--$mode" $pubMode --flavor $flavor `
            "--dart-define=PI4_ENV=$Environment" "--dart-define=PI4_API_BASE_URL=$api"
        if ($LASTEXITCODE -ne 0) { throw "Build failed for $flavor." }
        if ((Get-FileHash -LiteralPath 'pubspec.lock' -Algorithm SHA256).Hash -ne $lockHash) {
            throw 'Dependency lockfile changed during build.'
        }
        $artifact = "$dest/$flavor-$Environment-$mode.apk"
        Copy-Item -LiteralPath "build/app/outputs/flutter-apk/app-$flavor-$mode.apk" -Destination $artifact
        Get-FileHash -LiteralPath $artifact -Algorithm SHA256
    }
} finally {
    Pop-Location
}
