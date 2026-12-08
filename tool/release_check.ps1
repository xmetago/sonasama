# WhoBoom yayın kontrolü.
# flutter analyze, flutter test ve release appbundle çalıştırır; sonucu yazar.
# Kullanım (proje kökünden):  powershell -File tool/release_check.ps1

$ErrorActionPreference = "Continue"
$failed = New-Object System.Collections.Generic.List[string]

function Invoke-ReleaseStep {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string[]]$FlutterArgs
    )

    Write-Host ""
    Write-Host "=== $Name ==="
    try {
        & flutter @FlutterArgs
        $code = $LASTEXITCODE
    } catch {
        Write-Host $_
        $code = 1
    }

    if ($code -ne 0) {
        Write-Host "BASARISIZ: $Name (cikis kodu $code)"
        $script:failed.Add($Name)
    } else {
        Write-Host "TAMAM: $Name"
    }
}

Invoke-ReleaseStep -Name "flutter analyze" -FlutterArgs @("analyze", "--no-fatal-infos")
Invoke-ReleaseStep -Name "flutter test" -FlutterArgs @("test")
Invoke-ReleaseStep -Name "flutter build appbundle --release" -FlutterArgs @("build", "appbundle", "--release")

Write-Host ""
if ($failed.Count -gt 0) {
    Write-Host ("Yayin kontrolu basarisiz: " + ($failed -join ", "))
    exit 1
}

Write-Host "Yayin kontrolu tamam. Analyze, test ve appbundle basarili."
exit 0
