param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectDirectory,

    [Parameter(Mandatory = $true)]
    [string]$BuildOutputDirectory,

    [Parameter(Mandatory = $true)]
    [string]$AssemblyName
)

$ErrorActionPreference = 'Stop'
$markerPath = Join-Path $ProjectDirectory 'BuildMarker.cs'
$markerContent = Get-Content -LiteralPath $markerPath -Raw
if ($markerContent -notmatch 'Stamp\s*=\s*"v?(?<version>[^"]+)"') {
    throw "Could not read the version stamp from '$markerPath'."
}

$version = $Matches['version']
$distributionDirectory = Join-Path $ProjectDirectory 'dist'
$archivePath = Join-Path $distributionDirectory "$AssemblyName-$version.zip"
$temporaryArchivePath = Join-Path $distributionDirectory ([guid]::NewGuid().ToString('N') + '.zip')
$files = @(
    @{ Path = (Join-Path $BuildOutputDirectory "$AssemblyName.dll"); Name = "$AssemblyName.dll" },
    @{ Path = (Join-Path $BuildOutputDirectory "$AssemblyName.deps.json"); Name = "$AssemblyName.deps.json" },
    @{ Path = (Join-Path $BuildOutputDirectory 'mod.toml'); Name = 'mod.toml' },
    @{ Path = (Join-Path $ProjectDirectory 'LICENSE'); Name = 'LICENSE' }
)

foreach ($file in $files) {
    if (-not (Test-Path -LiteralPath $file.Path -PathType Leaf)) {
        throw "Required release file not found: '$($file.Path)'."
    }
}

New-Item -ItemType Directory -Path $distributionDirectory -Force | Out-Null
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::Open(
    $temporaryArchivePath,
    [System.IO.Compression.ZipArchiveMode]::Create
)
try {
    $null = $archive.CreateEntry("$AssemblyName/")
    foreach ($file in $files) {
        $entry = $archive.CreateEntry(
            "$AssemblyName/$($file.Name)",
            [System.IO.Compression.CompressionLevel]::Optimal
        )
        $inputStream = [System.IO.File]::OpenRead($file.Path)
        $output = $entry.Open()
        try {
            $inputStream.CopyTo($output)
        }
        finally {
            $output.Dispose()
            $inputStream.Dispose()
        }
    }
}
finally {
    $archive.Dispose()
}

Move-Item -LiteralPath $temporaryArchivePath -Destination $archivePath -Force
Write-Host "Release archive created: $archivePath"
