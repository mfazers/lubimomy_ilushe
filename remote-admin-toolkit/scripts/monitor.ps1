# Remote Admin Toolkit - Monitoring Script
# Runs periodically to check system status and report changes
# Author: System Administrator
# Version: 1.0

# Set execution policy if needed
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force -ErrorAction SilentlyContinue

# Log directory setup
$logDir = "$env:ProgramData\RemoteAdminToolkit\Logs"
if (!(Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}
$logFile = Join-Path $logDir "monitor_$(Get-Date -Format 'yyyyMMdd').log"

function Write-MonitorLog {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logEntry = "[$timestamp] [$Level] $Message"
    Add-Content -Path $logFile -Value $logEntry
    Write-Host $logEntry
}

Write-MonitorLog "Monitoring task started"

try {
    # Check AnyDesk service status
    $anydeskService = Get-Service -Name AnyDesk -ErrorAction SilentlyContinue
    if ($anydeskService) {
        if ($anydeskService.Status -ne "Running") {
            Write-MonitorLog "AnyDesk service is not running, attempting to start..." "WARNING"
            Start-Service AnyDesk
            Start-Sleep -Seconds 5  # Wait for service to start
            
            # Verify it started
            $anydeskService = Get-Service -Name AnyDesk
            if ($anydeskService.Status -eq "Running") {
                Write-MonitorLog "AnyDesk service started successfully" "INFO"
            } else {
                Write-MonitorLog "Failed to start AnyDesk service" "ERROR"
            }
        } else {
            Write-MonitorLog "AnyDesk service is running" "INFO"
        }
    } else {
        Write-MonitorLog "AnyDesk service not found on this system" "WARNING"
    }

    # Check SSH service status
    $sshService = Get-Service -Name sshd -ErrorAction SilentlyContinue
    if ($sshService) {
        if ($sshService.Status -ne "Running") {
            Write-MonitorLog "SSH service is not running, attempting to start..." "WARNING"
            Start-Service sshd
            Start-Sleep -Seconds 3  # Wait for service to start
            
            # Verify it started
            $sshService = Get-Service -Name sshd
            if ($sshService.Status -eq "Running") {
                Write-MonitorLog "SSH service started successfully" "INFO"
            } else {
                Write-MonitorLog "Failed to start SSH service" "ERROR"
            }
        } else {
            Write-MonitorLog "SSH service is running" "INFO"
        }
    } else {
        Write-MonitorLog "SSH service not found on this system" "WARNING"
    }

    # Check for AnyDesk ID changes (rare but possible after reinstall)
    $anydeskExe = "${env:ProgramFiles}\AnyDesk\AnyDesk.exe"
    if (Test-Path $anydeskExe) {
        try {
            $currentId = & $anydeskExe --get-id 2>$null
            if ($currentId -match '^\d{9}$') {
                # Compare with stored ID
                $storedIdPath = "$env:TEMP\RemoteAdminToolkit\anydesk_id.txt"
                if (Test-Path $storedIdPath) {
                    $storedId = Get-Content $storedIdPath -Raw
                    if ($storedId.Trim() -ne $currentId) {
                        Write-MonitorLog "AnyDesk ID changed from $storedId to $currentId" "WARNING"
                        
                        # Update stored ID
                        $currentId | Out-File -FilePath $storedIdPath -Encoding ASCII
                        
                        # Report the change
                        Report-IdChange -OldId $storedId.Trim() -NewId $currentId
                    }
                } else {
                    # Store the ID if not already stored
                    $currentId | Out-File -FilePath $storedIdPath -Encoding ASCII
                    Write-MonitorLog "New AnyDesk ID stored: $currentId" "INFO"
                }
            }
        } catch {
            Write-MonitorLog "Error checking AnyDesk ID: $($_.Exception.Message)" "ERROR"
        }
    }

    # Check system resources
    $memory = Get-Counter '\Memory\Available MBytes'
    $availableMemoryMB = [math]::Round($memory.CounterSamples.CookedValue, 2)
    $totalMemoryGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 2)
    $memoryPercentFree = [math]::Round(($availableMemoryMB * 1024) / ((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1MB) * 100, 2)
    
    Write-MonitorLog "Memory Status - Available: $availableMemoryMB MB, Total: $totalMemoryGB GB, Free: $memoryPercentFree%"
    
    # Alert if memory is low
    if ($memoryPercentFree -lt 10) {
        Write-MonitorLog "LOW MEMORY WARNING: Only $memoryPercentFree% memory available" "WARNING"
    }
    
    # Check disk space
    $driveC = Get-WmiObject -Class Win32_LogicalDisk -Filter "DeviceID='C:'"
    $freeSpaceGB = [math]::Round($driveC.FreeSpace / 1GB, 2)
    $totalSpaceGB = [math]::Round($driveC.Size / 1GB, 2)
    $percentFree = [math]::Round($driveC.FreeSpace / $driveC.Size * 100, 2)
    
    Write-MonitorLog "Disk C: Status - Free: $freeSpaceGB GB, Total: $totalSpaceGB GB, Free: $percentFree%"
    
    # Alert if disk space is low
    if ($percentFree -lt 10) {
        Write-MonitorLog "LOW DISK SPACE WARNING: Only $percentFree% free on C: drive" "WARNING"
    }
    
    # Update computer status in registry
    $regPath = "HKLM:\SOFTWARE\RemoteAdminToolkit"
    if (Test-Path $regPath) {
        $lastCheckin = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Set-ItemProperty -Path $regPath -Name "last_checkin" -Value $lastCheckin
        Write-MonitorLog "Status updated in registry" "INFO"
    }
    
    Write-MonitorLog "Monitoring task completed successfully" "SUCCESS"

} catch {
    Write-MonitorLog "Error in monitoring task: $($_.Exception.Message)" "ERROR"
}

function Report-IdChange {
    param(
        [string]$OldId,
        [string]$NewId
    )
    
    Write-MonitorLog "Reporting AnyDesk ID change from $OldId to $NewId" "INFO"
    
    # Prepare system information
    $systemInfo = @{
        hostname = $env:COMPUTERNAME
        old_anydesk_id = $OldId
        new_anydesk_id = $NewId
        ip_addresses = (Get-NetIPAddress -AddressFamily IPv4 -ValidLifetimeRemaining 0 | 
                       Where-Object {$_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*"}).IPAddress -join ", "
        timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        event_type = "id_change"
    }
    
    # Try to send notification about ID change
    try {
        # Load configuration
        $configPath = "..\config\settings.json"
        $config = @{}
        if (Test-Path $configPath) {
            $config = Get-Content $configPath -Raw | ConvertFrom-Json
        }
        
        # Send via configured methods
        if ($config.TelegramBotToken -and $config.TelegramChatId) {
            Send-IdChangeTelegram -Data $systemInfo -BotToken $config.TelegramBotToken -ChatId $config.TelegramChatId
        }
        
        if ($config.ApiUrl) {
            $jsonPayload = $systemInfo | ConvertTo-Json
            Invoke-RestMethod -Uri $config.ApiUrl -Method Post -Body $jsonPayload -ContentType "application/json" -ErrorAction SilentlyContinue
        }
        
    } catch {
        Write-MonitorLog "Error reporting ID change: $($_.Exception.Message)" "ERROR"
    }
}

function Send-IdChangeTelegram {
    param(
        [hashtable]$Data,
        [string]$BotToken,
        [string]$ChatId
    )
    
    try {
        $message = "⚠️ AnyDesk ID Changed:`n" +
                  "Hostname: $($Data.hostname)`n" +
                  "Old ID: $($Data.old_anydesk_id)`n" +
                  "New ID: $($Data.new_anydesk_id)`n" +
                  "Time: $($Data.timestamp)"
        
        $uri = "https://api.telegram.org/bot$BotToken/sendMessage"
        $body = @{
            chat_id = $ChatId
            text = $message
            parse_mode = "Markdown"
        }
        
        Invoke-RestMethod -Uri $uri -Method Post -Body $body -ContentType "application/x-www-form-urlencoded" -ErrorAction SilentlyContinue
    } catch {
        # Ignore errors for this function
    }
}