# Remote Admin Toolkit - Installation Guide

## Overview
The Remote Admin Toolkit provides comprehensive remote administration capabilities for Windows systems using AnyDesk for visual access and SSH for command-line access. This guide will walk you through the installation process.

## Prerequisites

### For Target Systems (Windows 10/11):
- Windows 10/11 (64-bit)
- Administrator privileges
- PowerShell 5.1 or higher
- Internet connection for initial setup
- .NET Framework 4.6 or higher

### For Central Server (Optional):
- Python 3.8 or higher
- Flask and SQLAlchemy (included in requirements.txt)

## Installation Steps

### 1. Prepare Configuration
Before starting the installation, prepare your configuration file:

1. Edit `config/settings.json` with your specific settings:
   - Telegram Bot Token (for notifications)
   - SMTP server settings (for email notifications)
   - Central API URL (if using central server)
   - AnyDesk and SSH security settings

### 2. Run the Deployment Script
1. Open PowerShell as Administrator
2. Navigate to the `deploy` directory
3. Run the main deployment script:
   ```powershell
   .\main_deploy.ps1
   ```

The script will:
- Download and install AnyDesk silently
- Configure AnyDesk with security settings
- Install and configure OpenSSH Server
- Retrieve the AnyDesk ID
- Send the ID to administrators via configured methods
- Register the computer in the system
- Set up monitoring tasks

### 3. Verify Installation
After installation completes:
1. Check the AnyDesk service is running: `Get-Service AnyDesk`
2. Verify SSH service is running: `Get-Service sshd`
3. Confirm firewall rules are in place
4. Review log files in `$env:ProgramData\RemoteAdminToolkit\Logs`

## Configuration Options

### Notification Methods
The system supports multiple notification methods for AnyDesk ID delivery:

1. **Telegram Bot**: Requires bot token and chat ID
2. **Discord Webhook**: Requires webhook URL
3. **Email**: Requires SMTP settings
4. **HTTP API**: For central server registration
5. **Local File**: For isolated networks

### Security Settings
- AnyDesk passwords are generated automatically
- SSH password authentication is disabled by default
- SSH key authentication is recommended
- Firewall rules are configured automatically

## Central Server Setup (Optional)

If you want to use a central server for managing all registered computers:

1. Install Python dependencies: `pip install -r deploy/requirements.txt`
2. Run the API server: `python server/api.py`
3. Configure the `api_url` in `config/settings.json`

The central server provides:
- Web dashboard for viewing all registered computers
- REST API for programmatic access
- Database storage for computer information
- Status monitoring

## Troubleshooting

### Common Issues:

1. **PowerShell Execution Policy**: If you encounter execution policy errors, run:
   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

2. **AnyDesk Installation Fails**: Ensure Internet connection and try manual installation first.

3. **SSH Service Not Starting**: Check Windows features and ensure OpenSSH Server is enabled.

4. **Firewall Blocking**: Verify firewall rules were created properly.

### Log Files
- Deployment logs: `$env:ProgramData\RemoteAdminToolkit\Logs\`
- Monitoring logs: `$env:ProgramData\RemoteAdminToolkit\Logs\monitor_*.log`
- Registration logs: `$env:ProgramData\RemoteAdminToolkit\Registration\`

## Post-Installation

Once installed, the system will:
- Automatically register the computer
- Send notifications to administrators
- Monitor service status
- Report AnyDesk ID changes
- Maintain computer registry

The AnyDesk ID will be available in:
- System notifications
- Local log files
- Central server (if configured)

## Uninstallation

To remove the Remote Admin Toolkit:
1. Remove scheduled tasks
2. Stop and uninstall services
3. Remove registry entries
4. Delete program data directory

For complete removal, run the cleanup script provided in the `utils` directory.