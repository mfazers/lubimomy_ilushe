# Get AnyDesk ID Script
# Retrieves the AnyDesk ID from a Windows machine
# Author: System Administrator
# Version: 1.0

function Get-AnyDeskId {
    <#
    .SYNOPSIS
        Retrieves the AnyDesk ID from the system
    .DESCRIPTION
        This function attempts multiple methods to retrieve the AnyDesk ID
        including command line interface and configuration files
    .EXAMPLE
        Get-AnyDeskId
    #>
    
    # Method 1: Try using the AnyDesk CLI
    $anydeskExe = "${env:ProgramFiles}\AnyDesk\AnyDesk.exe"
    
    if (Test-Path $anydeskExe) {
        try {
            $idResult = & $anydeskExe --get-id 2>$null
            if ($idResult -match '^\d{9}$') {
                Write-Output $idResult
                return $idResult
            }
        } catch {
            Write-Verbose "CLI method failed: $($_.Exception.Message)"
        }
    }
    
    # Method 2: Read from configuration file
    $configPaths = @(
        "$env:AppData\AnyDesk\user.conf",
        "$env:ProgramData\AnyDesk\service.conf"
    )
    
    foreach ($configPath in $configPaths) {
        if (Test-Path $configPath) {
            try {
                $configContent = Get-Content $configPath -Raw
                if ($configContent -match 'id=(\d{9})') {
                    $extractedId = $matches[1]
                    Write-Output $extractedId
                    return $extractedId
                }
            } catch {
                Write-Verbose "Failed to read config file $configPath : $($_.Exception.Message)"
            }
        }
    }
    
    # Method 3: Try alternate installation paths
    $altPaths = @(
        "${env:ProgramFiles(x86)}\AnyDesk\AnyDesk.exe",
        "$env:LOCALAPPDATA\AnyDesk\AnyDesk.exe"
    )
    
    foreach ($exePath in $altPaths) {
        if (Test-Path $exePath) {
            try {
                $idResult = & $exePath --get-id 2>$null
                if ($idResult -match '^\d{9}$') {
                    Write-Output $idResult
                    return $idResult
                }
            } catch {
                Write-Verbose "CLI method failed for $exePath : $($_.Exception.Message)"
            }
        }
    }
    
    Write-Error "Could not retrieve AnyDesk ID using any method"
    return $null
}

# Function to validate AnyDesk ID format
function Test-AnyDeskIdFormat {
    param([string]$Id)
    
    if ($Id -match '^\d{9}$') {
        return $true
    }
    return $false
}

# Main execution
$id = Get-AnyDeskId

if ($id) {
    if (Test-AnyDeskIdFormat -Id $id) {
        Write-Host "AnyDesk ID: $id" -ForegroundColor Green
        # Also save to a temporary file for other scripts to access
        $outputDir = "$env:TEMP\RemoteAdminToolkit"
        if (!(Test-Path $outputDir)) {
            New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
        }
        $id | Out-File -FilePath "$outputDir\anydesk_id.txt" -Encoding ASCII
        Write-Host "AnyDesk ID also saved to: $outputDir\anydesk_id.txt" -ForegroundColor Yellow
    } else {
        Write-Error "Retrieved ID does not match expected format (9 digits): $id"
    }
} else {
    Write-Error "Failed to retrieve AnyDesk ID"
    exit 1
}