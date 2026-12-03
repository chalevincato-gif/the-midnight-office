param([string]$JavaHome = "")
$ErrorActionPreference = "Stop"
if ($JavaHome) { $env:JAVA_HOME = $JavaHome }
Push-Location $PSScriptRoot
try {
    if (Test-Path -LiteralPath ".env") {
        foreach ($line in Get-Content -LiteralPath ".env" -Encoding utf8) {
            if ($line -match '^\s*(POSTGRES_DB|POSTGRES_USER|POSTGRES_PASSWORD|POSTGRES_PORT)\s*=(.*)$') {
                [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2].Trim().Trim('"').Trim("'"), "Process")
            }
        }
    }
    & sbt run
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
