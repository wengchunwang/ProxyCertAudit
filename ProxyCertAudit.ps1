# ================================
# Enterprise Proxy Root CA Audit Tool v4
# Author: 
# ================================
param(
	[string]$CertThumbprint = "PUT_YOUR_THUMBPRINT_HERE",
    [string]$CertFilePath   = "\\fileserver\cert\ProxyrootCA.crt",
    [string]$SearchBase     = "OU=Workstations,DC=example,DC=com",
    [int]$ThrottleLimit     = 20,
    [int]$TimeoutSec        = 10,
    [switch]$AutoRemediate
)

Import-Module ActiveDirectory

Write-Host "=== Proxy Root CA Audit Start ===" -ForegroundColor Cyan

# === Pre-filter targets (HIGHLY recommended) ===
$Computers = Get-ADComputer -SearchBase $SearchBase -Filter 'Enabled -eq $true' |
             Select-Object -ExpandProperty Name

Write-Host "Total AD targets: $($Computers.Count)"

$Computers = $Computers | Where-Object {
    Test-Connection $_ -Count 1 -Quiet -ErrorAction SilentlyContinue
}

$Computers = $Computers | Where-Object {
    Test-WSMan $_ -ErrorAction SilentlyContinue
}

Write-Host "Online & WinRM ready targets: $($Computers.Count)"

# 建立 Runspace Pool
$Pool = [runspacefactory]::CreateRunspacePool(1, $ThrottleLimit)
$Pool.Open()

$Jobs = @()

foreach ($Computer in $Computers) {

    $PowerShell = [powershell]::Create()
    $PowerShell.RunspacePool = $Pool

    [void]$PowerShell.AddScript({
        param($Computer, $CertThumbprint, $CertFilePath, $AutoRemediate, $TimeoutSec)

        try {
            $SessionOption = New-PSSessionOption -OperationTimeout ($TimeoutSec * 1000)

            $Result = Invoke-Command -ComputerName $Computer -ScriptBlock {

                param($CertThumbprint, $CertFilePath, $AutoRemediate)

                $certs = Get-ChildItem Cert:\LocalMachine\Root

                $match = $certs | Where-Object Thumbprint -eq $CertThumbprint
                $sameName = $certs | Where-Object Subject -like "*ProxyrootCA*"

                if ($match) {
                    "OK"
                }
                elseif ($sameName) {
                    "WRONG_CERT"
                }
                else {
                    if ($AutoRemediate) {
                        try {
                            certutil -addstore root $CertFilePath | Out-Null
                            "REMEDIATED"
                        } catch {
                            "REMEDIATE_FAILED"
                        }
                    } else {
                        "MISSING"
                    }
                }

            } -ArgumentList $CertThumbprint, $CertFilePath, $AutoRemediate `
              -SessionOption $SessionOption -ErrorAction Stop

            [PSCustomObject]@{
                Computer = $Computer
                Status   = $Result
            }

        } catch {
            [PSCustomObject]@{
                Computer = $Computer
                Status   = "OFFLINE_OR_ERROR"
            }
        }

    }).AddArgument($Computer).
       AddArgument($CertThumbprint).
       AddArgument($CertFilePath).
       AddArgument($AutoRemediate).
       AddArgument($TimeoutSec)

    $Jobs += [PSCustomObject]@{
        Pipe = $PowerShell
        Handle = $PowerShell.BeginInvoke()
    }
}

# 收集結果
$Results = foreach ($Job in $Jobs) {
    try {
        $Job.Pipe.EndInvoke($Job.Handle)
    } catch {
        [PSCustomObject]@{
            Computer = "UNKNOWN"
            Status   = "THREAD_ERROR"
        }
    } finally {
        $Job.Pipe.Dispose()
    }
}

$Pool.Close()
$Pool.Dispose()

# 輸出報表
$OutputFile = "C:\Temp\ProxyCert_Audit_$(Get-Date -Format yyyyMMdd_HHmm).csv"
$Results | Export-Csv $OutputFile -NoTypeInformation -Encoding UTF8

Write-Host "=== Audit Completed ===" -ForegroundColor Green
Write-Host "Report: $OutputFile"

# 統計
$Results | Group-Object Status | Sort-Object Count -Descending |
Format-Table Name, Count -AutoSize