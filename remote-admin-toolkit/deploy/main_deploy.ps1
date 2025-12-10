# Main Deployment Script for Remote Administration Toolkit
# This script installs and configures AnyDesk and SSH for remote administration
# Author: System Administrator
# Version: 1.0
# Date: 2025-01-01

param(
    [switch]$Quiet = $false,
    [switch]$SkipValidation = $false,
    [string]$ConfigPath = "..\config\settings.json"
)

#Requires -RunAsAdministrator

Write-Host "Remote Administration Toolkit - Main Deployment Script" -ForegroundColor Green
Write-Host "====================================================" -ForegroundColor Green

# Import configuration
$config = @{}
if (Test-Path $ConfigPath) {
    $config = Get-Content $ConfigPath -Raw | ConvertFrom-Json
    Write-Host "Configuration loaded from $ConfigPath" -ForegroundColor Yellow
} else {
    Write-Warning "Configuration file not found at $ConfigPath. Using defaults."
}

# Check if running as administrator
if (-NOT ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")) {
    Write-Error "This script requires administrator privileges. Please run as Administrator."
    exit 1
}

# Log file setup
$logDir = "$env:ProgramData\RemoteAdminToolkit\Logs"
if (!(Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}
$logFile = Join-Path $logDir "deployment_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logEntry = "[$timestamp] [$Level] $Message"
    Add-Content -Path $logFile -Value $logEntry
    switch ($Level) {
        "ERROR" { Write-Host $logEntry -ForegroundColor Red }
        "WARNING" { Write-Host $logEntry -ForegroundColor Yellow }
        "SUCCESS" { Write-Host $logEntry -ForegroundColor Green }
        default { Write-Host $logEntry -ForegroundColor White }
    }
}

Write-Log "Starting deployment process"

# Function to check prerequisites
function Test-Prerequisites {
    Write-Log "Checking prerequisites..."
    
    # Check Windows version
    $osVersion = [System.Environment]::OSVersion.Version
    if ($osVersion.Major -lt 10) {
        Write-Log "Unsupported Windows version: $($osVersion.ToString())" "ERROR"
        return $false
    }
    
    # Check PowerShell version
    if ($PSVersionTable.PSVersion.Major -lt 5) {
        Write-Log "PowerShell 5.0 or higher required. Current version: $($PSVersionTable.PSVersion)" "ERROR"
        return $false
    }
    
    Write-Log "All prerequisites met"
    return $true
}

# Function to download file with retry
function Invoke-DownloadWithRetry {
    param(
        [string]$Url,
        [string]$OutFile,
        [int]$MaxRetries = 3,
        [int]$DelaySeconds = 5
    )
    
    $retryCount = 0
    while ($retryCount -lt $MaxRetries) {
        try {
            Write-Log "Downloading $Url to $OutFile (Attempt $($retryCount + 1))"
            Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing -TimeoutSec 30
            Write-Log "Successfully downloaded $OutFile"
            return $true
        } catch {
            $retryCount++
            Write-Log "Download failed: $_.Exception.Message (Attempt $retryCount of $MaxRetries)" "WARNING"
            if ($retryCount -lt $MaxRetries) {
                Start-Sleep -Seconds $DelaySeconds
            }
        }
    }
    Write-Log "Failed to download $Url after $MaxRetries attempts" "ERROR"
    return $false
}

# Step 1: Install AnyDesk
function Install-AnyDesk {
    Write-Log "Starting AnyDesk installation..."
    
    $tempDir = Join-Path $env:TEMP "AnyDeskSetup"
    if (!(Test-Path $tempDir)) {
        New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
    }
    
    $installerPath = Join-Path $tempDir "AnyDesk-Installer.exe"
    $anydeskUrl = "https://download.anydesk.com/AnyDesk.exe"
    
    if (Test-Path $installerPath) {
        Remove-Item $installerPath -Force
    }
    
    if (!(Invoke-DownloadWithRetry -Url $anydeskUrl -OutFile $installerPath)) {
        Write-Log "Failed to download AnyDesk installer" "ERROR"
        return $false
    }
    
    # Run silent installation
    $installArgs = @(
        "/S",  # Silent install
        "/norestart",  # No restart
        "/allusers",  # Install for all users
        "/verysilent"  # Very silent
    )
    
    Write-Log "Installing AnyDesk silently..."
    $process = Start-Process -FilePath $installerPath -ArgumentList $installArgs -Wait -PassThru
    
    if ($process.ExitCode -eq 0) {
        Write-Log "AnyDesk installed successfully"
        
        # Wait for service to be available
        Start-Sleep -Seconds 5
        
        # Verify installation
        $anydeskExe = "${env:ProgramFiles}\AnyDesk\AnyDesk.exe"
        if (Test-Path $anydeskExe) {
            Write-Log "AnyDesk executable verified at $anydeskExe"
            
            # Enable AnyDesk service
            Start-Process -FilePath $anydeskExe -ArgumentList "--install-service" -Wait
            
            # Configure AnyDesk with security settings
            Configure-AnyDeskSecurity
            
            return $true
        } else {
            Write-Log "AnyDesk installation verification failed" "ERROR"
            return $false
        }
    } else {
        Write-Log "AnyDesk installation failed with exit code $($process.ExitCode)" "ERROR"
        return $false
    }
}

# Function to configure AnyDesk security settings
function Configure-AnyDeskSecurity {
    Write-Log "Configuring AnyDesk security settings..."
    
    $anydeskExe = "${env:ProgramFiles}\AnyDesk\AnyDesk.exe"
    
    # Generate random password for AnyDesk
    $password = -join ((65..90) + (97..122) + (48..57) | Get-Random -Count 12 | % {[char]$_})
    
    # Set password
    Start-Process -FilePath $anydeskExe -ArgumentList "--set-password", $password -Wait
    
    # Enable unattended access with password
    Start-Process -FilePath $anydeskExe -ArgumentList "--set-option", "security.password_save=false" -Wait
    Start-Process -FilePath $anydeskExe -ArgumentList "--set-option", "security.confirm_connection=true" -Wait
    
    # Save password to secure location for admin reference
    $securePasswordPath = "$env:ProgramData\RemoteAdminToolkit\anydesk_password.txt"
    $secureDir = Split-Path $securePasswordPath -Parent
    if (!(Test-Path $secureDir)) {
        New-Item -ItemType Directory -Path $secureDir -Force | Out-Null
    }
    
    # Encrypt and store password
    $secureString = ConvertTo-SecureString $password -AsPlainText -Force
    $encryptedPassword = ConvertFrom-SecureString $secureString
    $encryptedPassword | Out-File $securePasswordPath -Force
    
    # Set restrictive permissions
    $acl = Get-Acl $securePasswordPath
    $acl.SetAccessRuleProtection($true, $false)  # Disable inheritance
    $accessRule = New-Object System.Security.AccessControl.FileSystemAccessRule("SYSTEM", "Read", "Allow")
    $acl.SetAccessRule($accessRule)
    $accessRule = New-Object System.Security.AccessControl.FileSystemAccessRule("Administrators", "Read", "Allow")
    $acl.SetAccessRule($accessRule)
    Set-Acl $securePasswordPath -AclObject $acl
    
    Write-Log "AnyDesk security configured with generated password (stored securely)"
}

# Step 2: Setup SSH Server
function Setup-SSHServer {
    Write-Log "Setting up SSH server..."
    
    # Check if OpenSSH Server feature is available
    $sshFeature = Get-WindowsCapability -Online | Where-Object Name -like 'OpenSSH.Server*'
    
    if ($sshFeature.State -eq 'Installed') {
        Write-Log "OpenSSH Server is already installed"
    } else {
        Write-Log "Installing OpenSSH Server feature..."
        $result = Add-WindowsCapability -Online -Name $sshFeature.Name
        
        if ($result.State -eq 'Installed') {
            Write-Log "OpenSSH Server installed successfully"
        } else {
            Write-Log "Failed to install OpenSSH Server" "ERROR"
            return $false
        }
    }
    
    # Start and enable SSH service
    Write-Log "Starting SSH service..."
    Start-Service sshd
    Set-Service sshd -StartupType Automatic
    
    # Configure firewall for SSH
    $firewallRule = Get-NetFirewallRule -Name "OpenSSH-Server-In-TCP" -ErrorAction SilentlyContinue
    if ($firewallRule) {
        Write-Log "SSH firewall rule already exists"
    } else {
        Write-Log "Creating SSH firewall rule..."
        New-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -Description 'Inbound rule for SSH' -Protocol TCP -LocalPort 22 -Action Allow
    }
    
    # Configure SSH server
    Configure-SSHSettings
    
    # Create admin user if needed
    Create-AdminUser
    
    return $true
}

# Function to configure SSH settings
function Configure-SSHSettings {
    Write-Log "Configuring SSH server settings..."
    
    $sshdConfigPath = "$env:ProgramData\ssh\sshd_config"
    
    # Backup original config
    Copy-Item $sshdConfigPath "$sshdConfigPath.backup" -Force
    
    # Read current config
    $configLines = Get-Content $sshdConfigPath
    
    # Modify settings
    $newConfig = @()
    foreach ($line in $configLines) {
        # Skip commented lines that we want to modify
        if ($line -match '^#?Port\s+\d+') {
            $newConfig += "#Port 22 - Original setting"
            $newConfig += "Port 22"
        } elseif ($line -match '^#?PasswordAuthentication\s+\w+') {
            $newConfig += "#PasswordAuthentication yes - Original setting"
            $newConfig += "PasswordAuthentication no"
        } elseif ($line -match '^#?PubkeyAuthentication\s+\w+') {
            $newConfig += "#PubkeyAuthentication yes - Original setting"
            $newConfig += "PubkeyAuthentication yes"
        } elseif ($line -match '^#?PermitRootLogin\s+\w+') {
            $newConfig += "#PermitRootLogin yes - Original setting"
            $newConfig += "PermitRootLogin no"
        } elseif ($line -match '^#?ClientAliveInterval\s+\d+') {
            $newConfig += "#ClientAliveInterval 0 - Original setting"
            $newConfig += "ClientAliveInterval 60"
        } elseif ($line -match '^#?ClientAliveCountMax\s+\d+') {
            $newConfig += "#ClientAliveCountMax 3 - Original setting"
            $newConfig += "ClientAliveCountMax 3"
        } elseif ($line -match '^#?MaxAuthTries\s+\d+') {
            $newConfig += "#MaxAuthTries 6 - Original setting"
            $newConfig += "MaxAuthTries 3"
        } else {
            $newConfig += $line
        }
    }
    
    # Add our custom settings at the end
    $newConfig += ""
    $newConfig += "# Custom settings for Remote Admin Toolkit"
    $newConfig += "AllowUsers administrator"
    $newConfig += "AllowTcpForwarding yes"
    $newConfig += "X11Forwarding no"
    $newConfig += "PrintMotd no"
    
    # Write new config
    $newConfig | Out-File -FilePath $sshdConfigPath -Encoding ASCII
    
    # Restart SSH service to apply changes
    Restart-Service sshd
    
    Write-Log "SSH server configured"
}

# Function to create admin user
function Create-AdminUser {
    Write-Log "Creating SSH admin user..."
    
    # Check if 'administrator' user exists (should already exist on Windows)
    $userExists = Get-LocalUser -Name "administrator" -ErrorAction SilentlyContinue
    
    if ($userExists) {
        Write-Log "Administrator user already exists"
    } else {
        Write-Log "Administrator user not found - please ensure it exists" "WARNING"
    }
    
    # Generate SSH key pair for admin
    $sshDir = "$env:ProgramData\ssh\admin_keys"
    if (!(Test-Path $sshDir)) {
        New-Item -ItemType Directory -Path $sshDir -Force | Out-Null
    }
    
    # Generate host keys if they don't exist
    $hostKeyPath = "$env:ProgramData\ssh\ssh_host_rsa_key"
    if (!(Test-Path $hostKeyPath)) {
        Write-Log "Generating SSH host keys..."
        & "$env:ProgramFiles\OpenSSH\ssh-keygen.exe" -A
    }
    
    Write-Log "SSH admin setup completed"
}

# Step 3: Get AnyDesk ID
function Get-AnyDeskId {
    Write-Log "Getting AnyDesk ID..."
    
    $anydeskExe = "${env:ProgramFiles}\AnyDesk\AnyDesk.exe"
    
    if (Test-Path $anydeskExe) {
        try {
            $idResult = & $anydeskExe --get-id
            if ($idResult -match '^\d{9}$') {
                Write-Log "AnyDesk ID retrieved: $idResult"
                return $idResult
            } else {
                Write-Log "Invalid AnyDesk ID format received: $idResult" "WARNING"
                
                # Alternative method: read from config file
                $configPath = "$env:AppData\AnyDesk\user.conf"
                if (Test-Path $configPath) {
                    $configContent = Get-Content $configPath -Raw
                    if ($configContent -match 'id=(\d{9})') {
                        $extractedId = $matches[1]
                        Write-Log "AnyDesk ID extracted from config: $extractedId"
                        return $extractedId
                    }
                }
                
                Write-Log "Could not retrieve AnyDesk ID" "ERROR"
                return $null
            }
        } catch {
            Write-Log "Error getting AnyDesk ID: $($_.Exception.Message)" "ERROR"
            return $null
        }
    } else {
        Write-Log "AnyDesk executable not found at $anydeskExe" "ERROR"
        return $null
    }
}

# Step 4: Send ID via various methods
function Send-AnyDeskId {
    param([string]$AnyDeskId)
    
    Write-Log "Sending AnyDesk ID: $AnyDeskId"
    
    # Get system information
    $computerInfo = Get-ComputerInfo
    $hostname = $env:COMPUTERNAME
    $ipAddresses = (Get-NetIPAddress -AddressFamily IPv4 -ValidLifetimeRemaining 0 | 
                   Where-Object {$_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*"}).IPAddress
    
    # Prepare message data
    $messageData = @{
        hostname = $hostname
        anydesk_id = $AnyDeskId
        ip_addresses = $ipAddresses -join ", "
        os_version = $computerInfo.WindowsVersion
        manufacturer = $computerInfo.CsManufacturer
        model = $computerInfo.CsModel
        timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    }
    
    # Try sending via different methods based on configuration
    $methods = @()
    
    # Method 1: Telegram Bot (if configured)
    if ($config.TelegramBotToken -and $config.TelegramChatId) {
        $methods += "telegram"
        Send-TelegramMessage -Data $messageData -BotToken $config.TelegramBotToken -ChatId $config.TelegramChatId
    }
    
    # Method 2: HTTP API (if configured)
    if ($config.ApiUrl) {
        $methods += "api"
        Send-HttpApiMessage -Data $messageData -ApiUrl $config.ApiUrl
    }
    
    # Method 3: Local file logging
    $methods += "file"
    Send-FileMessage -Data $messageData
    
    # Method 4: Email (if configured)
    if ($config.SmtpServer -and $config.EmailTo) {
        $methods += "email"
        Send-EmailMessage -Data $messageData
    }
    
    Write-Log "Sent AnyDesk ID using methods: $($methods -join ', ')"
}

# Sub-function to send via Telegram
function Send-TelegramMessage {
    param(
        [hashtable]$Data,
        [string]$BotToken,
        [string]$ChatId
    )
    
    try {
        $message = "🖥️ New Computer Registered:`n" +
                  "Hostname: $($Data.hostname)`n" +
                  "AnyDesk ID: $($Data.anydesk_id)`n" +
                  "IP Addresses: $($Data.ip_addresses)`n" +
                  "OS: $($Data.os_version)`n" +
                  "Time: $($Data.timestamp)"
        
        $uri = "https://api.telegram.org/bot$BotToken/sendMessage"
        $body = @{
            chat_id = $ChatId
            text = $message
            parse_mode = "Markdown"
        }
        
        $response = Invoke-RestMethod -Uri $uri -Method Post -Body $body -ContentType "application/x-www-form-urlencoded"
        
        Write-Log "Telegram message sent successfully"
    } catch {
        Write-Log "Failed to send Telegram message: $($_.Exception.Message)" "ERROR"
    }
}

# Sub-function to send via HTTP API
function Send-HttpApiMessage {
    param(
        [hashtable]$Data,
        [string]$ApiUrl
    )
    
    try {
        $jsonPayload = $Data | ConvertTo-Json
        $response = Invoke-RestMethod -Uri $ApiUrl -Method Post -Body $jsonPayload -ContentType "application/json"
        Write-Log "HTTP API message sent successfully"
    } catch {
        Write-Log "Failed to send HTTP API message: $($_.Exception.Message)" "ERROR"
    }
}

# Sub-function to log to file
function Send-FileMessage {
    param([hashtable]$Data)
    
    $logDir = "$env:ProgramData\RemoteAdminToolkit\Registration"
    if (!(Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    
    $logFile = Join-Path $logDir "registration_log.csv"
    $csvLine = "$($Data.timestamp),$($Data.hostname),$($Data.anydesk_id),$($Data.ip_addresses)"
    
    # Create header if file doesn't exist
    if (!(Test-Path $logFile)) {
        "Timestamp,Hostname,AnyDeskID,IPAddresses" | Out-File $logFile -Encoding UTF8
    }
    
    $csvLine | Out-File $logFile -Append -Encoding UTF8
    Write-Log "Registration logged to file: $logFile"
}

# Sub-function to send email
function Send-EmailMessage {
    param([hashtable]$Data)
    
    try {
        $subject = "New Computer Registration: $($Data.hostname)"
        $body = @"
New computer registered in remote administration system:

Hostname: $($Data.hostname)
AnyDesk ID: $($Data.anydesk_id)
IP Addresses: $($Data.ip_addresses)
OS Version: $($Data.os_version)
Manufacturer: $($Data.manufacturer)
Model: $($Data.model)
Registration Time: $($Data.timestamp)
"@
        
        $params = @{
            SmtpServer = $config.SmtpServer
            Port = $config.SmtpPort ? $config.SmtpPort : 25
            From = $config.EmailFrom ? $config.EmailFrom : "admin@$($env:COMPUTERNAME).local"
            To = $config.EmailTo
            Subject = $subject
            Body = $body
        }
        
        if ($config.SmtpUsername -and $config.SmtpPassword) {
            $securePassword = ConvertTo-SecureString $config.SmtpPassword -AsPlainText -Force
            $credential = New-Object System.Management.Automation.PSCredential($config.SmtpUsername, $securePassword)
            $params.Add("Credential", $credential)
            $params.Add("UseSSL", $true)
        }
        
        Send-MailMessage @params
        Write-Log "Email notification sent"
    } catch {
        Write-Log "Failed to send email: $($_.Exception.Message)" "ERROR"
    }
}

# Step 5: Register computer in central system
function Register-ComputerInSystem {
    param([string]$AnyDeskId)
    
    Write-Log "Registering computer in central system..."
    
    # Collect comprehensive system information
    $systemInfo = @{
        hostname = $env:COMPUTERNAME
        anydesk_id = $AnyDeskId
        mac_address = (Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object {$_.IPEnabled}).MACAddress -join ", "
        ip_addresses = (Get-NetIPAddress -AddressFamily IPv4 -ValidLifetimeRemaining 0 | 
                       Where-Object {$_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*"}).IPAddress -join ", "
        os_version = (Get-ComputerInfo).WindowsVersion
        os_build = (Get-ComputerInfo).WindowsBuildLabEx
        processor = (Get-CimInstance Win32_Processor).Name
        memory_gb = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 2)
        disk_size_gb = [math]::Round((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").Size / 1GB, 2)
        manufacturer = (Get-ComputerInfo).CsManufacturer
        model = (Get-ComputerInfo).CsModel
        registration_date = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        status = "active"
    }
    
    # Save to local registry for tracking
    $regPath = "HKLM:\SOFTWARE\RemoteAdminToolkit"
    if (!(Test-Path $regPath)) {
        New-Item -Path $regPath -Force | Out-Null
    }
    
    $systemInfo.GetEnumerator() | ForEach-Object {
        Set-ItemProperty -Path $regPath -Name $_.Key -Value $_.Value
    }
    
    Write-Log "Computer registered locally with ID: $AnyDeskId"
    
    # Send registration to central server if configured
    if ($config.ApiUrl) {
        try {
            $jsonPayload = $systemInfo | ConvertTo-Json
            $response = Invoke-RestMethod -Uri $config.ApiUrl -Method Post -Body $jsonPayload -ContentType "application/json"
            Write-Log "Computer registered in central system"
        } catch {
            Write-Log "Central registration failed: $($_.Exception.Message)" "WARNING"
        }
    }
}

# Step 6: Setup scheduled task for monitoring
function Setup-MonitoringTask {
    Write-Log "Setting up monitoring task..."
    
    $taskName = "RemoteAdminToolkit-Monitor"
    $scriptPath = Join-Path $PSScriptRoot "..\scripts\monitor.ps1"
    
    # Create the monitoring script if it doesn't exist
    if (!(Test-Path $scriptPath)) {
        $monitorScript = @"
# Remote Admin Toolkit - Monitoring Script
# Runs periodically to check system status and report changes

`$logDir = "`$env:ProgramData\RemoteAdminToolkit\Logs"
if (!(`$logDir)) {
    New-Item -ItemType Directory -Path `$logDir -Force | Out-Null
}
`$logFile = Join-Path `$logDir "monitor_`$(Get-Date -Format 'yyyyMMdd').log"

function Write-MonitorLog {
    param([string]`$Message)
    `$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    `$logEntry = "[`$timestamp] `$Message"
    Add-Content -Path `$logFile -Value `$logEntry
}

Write-MonitorLog "Monitoring task started"

# Check AnyDesk service status
`$anydeskService = Get-Service -Name AnyDesk -ErrorAction SilentlyContinue
if (`$anydeskService.Status -ne "Running") {
    Write-MonitorLog "AnyDesk service is not running, attempting to start..."
    Start-Service AnyDesk
}

# Check SSH service status
`$sshService = Get-Service -Name sshd -ErrorAction SilentlyContinue
if (`$sshService.Status -ne "Running") {
    Write-MonitorLog "SSH service is not running, attempting to start..."
    Start-Service sshd
}

# Check for AnyDesk ID changes (rare but possible)
`$currentId = & "${env:ProgramFiles}\AnyDesk\AnyDesk.exe" --get-id 2>`$null
if (`$currentId -match '^\d{9}$') {
    # Compare with stored ID and alert if changed
    # Implementation would depend on how IDs are stored/tracked
}

Write-MonitorLog "Monitoring task completed"
"@
        $scriptPathDir = Split-Path $scriptPath -Parent
        if (!(Test-Path $scriptPathDir)) {
            New-Item -ItemType Directory -Path $scriptPathDir -Force | Out-Null
        }
        Set-Content -Path $scriptPath -Value $monitorScript
    }
    
    # Define the action for the scheduled task
    $action = New-ScheduledTaskAction -Execute "PowerShell.exe" -Argument "-ExecutionPolicy Bypass -File `"$scriptPath`""
    
    # Define the trigger (daily at 8 AM and 8 PM)
    $trigger = @(
        New-ScheduledTaskTrigger -Daily -At "8:00AM"
        New-ScheduledTaskTrigger -Daily -At "8:00PM"
    )
    
    # Define principal (run with highest privileges)
    $principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
    
    # Define settings
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RunOnlyIfNetworkAvailable
    
    # Register the task
    try {
        Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description "Remote Admin Toolkit - System monitoring and maintenance" -Force
        Write-Log "Monitoring task created successfully"
    } catch {
        Write-Log "Failed to create monitoring task: $($_.Exception.Message)" "ERROR"
    }
}

# Main execution flow
try {
    if (-not $SkipValidation) {
        if (-not (Test-Prerequisites)) {
            throw "Prerequisites check failed"
        }
    }
    
    Write-Log "Installing AnyDesk..."
    if (Install-AnyDesk) {
        Write-Log "AnyDesk installation completed successfully" "SUCCESS"
    } else {
        throw "AnyDesk installation failed"
    }
    
    Write-Log "Setting up SSH server..."
    if (Setup-SSHServer) {
        Write-Log "SSH setup completed successfully" "SUCCESS"
    } else {
        throw "SSH setup failed"
    }
    
    # Wait a bit for services to fully initialize
    Start-Sleep -Seconds 10
    
    Write-Log "Retrieving AnyDesk ID..."
    $anydeskId = Get-AnyDeskId
    if ($anydeskId) {
        Write-Log "AnyDesk ID obtained: $anydeskId" "SUCCESS"
        
        Write-Log "Sending AnyDesk ID to administrator..."
        Send-AnyDeskId -AnyDeskId $anydeskId
        
        Write-Log "Registering computer in system..."
        Register-ComputerInSystem -AnyDeskId $anydeskId
    } else {
        Write-Log "Failed to obtain AnyDesk ID" "ERROR"
    }
    
    Write-Log "Setting up monitoring..."
    Setup-MonitoringTask
    
    Write-Log "Deployment completed successfully!" "SUCCESS"
    Write-Host "`nSUMMARY:" -ForegroundColor Green
    Write-Host "- AnyDesk installed and configured" -ForegroundColor Green
    Write-Host "- SSH server enabled and secured" -ForegroundColor Green
    if ($anydeskId) {
        Write-Host "- AnyDesk ID: $anydeskId" -ForegroundColor Cyan
    }
    Write-Host "- Services running and monitored" -ForegroundColor Green
    Write-Host "- Scheduled tasks created" -ForegroundColor Green
    Write-Host "- Logs saved to: $logFile" -ForegroundColor Yellow
    
} catch {
    Write-Log "Deployment failed: $($_.Exception.Message)" "ERROR"
    Write-Error $_.Exception.Message
    exit 1
}