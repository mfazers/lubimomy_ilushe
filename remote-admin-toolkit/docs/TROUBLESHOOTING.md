# Remote Admin Toolkit - Troubleshooting Guide

## Overview
This guide provides solutions to common issues encountered when using the Remote Admin Toolkit. It covers problems with installation, configuration, and operation of the system.

## Common Installation Issues

### PowerShell Execution Policy Errors
**Problem**: Getting execution policy errors when running scripts.

**Solution**: 
1. Run PowerShell as Administrator
2. Set execution policy:
   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```
3. Or run the script with bypass:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\main_deploy.ps1
   ```

### AnyDesk Installation Fails
**Problem**: AnyDesk installation fails during deployment.

**Causes and Solutions**:
1. **Network Issues**: Check internet connectivity and proxy settings
2. **Antivirus Interference**: Temporarily disable antivirus or add exceptions
3. **Previous Installation**: Uninstall any existing AnyDesk installations first
4. **Permissions**: Ensure running as Administrator

### OpenSSH Server Feature Not Available
**Problem**: SSH server installation fails.

**Solution**:
1. Manually install the OpenSSH Server feature:
   ```powershell
   Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
   ```
2. Start and configure the service:
   ```powershell
   Start-Service sshd
   Set-Service sshd -StartupType Automatic
   ```

## Service-Related Issues

### AnyDesk Service Not Starting
**Problem**: AnyDesk service fails to start.

**Diagnostic Steps**:
1. Check service status: `Get-Service AnyDesk`
2. Check if AnyDesk executable exists: `Test-Path "${env:ProgramFiles}\AnyDesk\AnyDesk.exe"`
3. Manually start: `Start-Service AnyDesk`

**Solutions**:
1. Reinstall AnyDesk manually
2. Check Windows Event Logs for errors
3. Verify installation path and permissions

### SSH Service Failing
**Problem**: SSH service stops working or fails to start.

**Diagnostic Steps**:
1. Check service: `Get-Service sshd`
2. Review SSH configuration: `$env:ProgramData\ssh\sshd_config`
3. Check Windows Event Logs

**Solutions**:
1. Reset SSH configuration:
   ```powershell
   Get-WindowsCapability -Online | Where-Object Name -like 'OpenSSH*' | Remove-WindowsCapability -Online
   Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
   ```
2. Restart the service: `Restart-Service sshd`

## Network and Connectivity Issues

### Firewall Blocking Access
**Problem**: Remote connections are blocked by firewall.

**Solutions**:
1. Verify firewall rules exist:
   ```powershell
   Get-NetFirewallRule -Name "OpenSSH-Server-In-TCP"
   Get-NetFirewallRule | Where-Object DisplayName -like "*AnyDesk*"
   ```
2. Create firewall rules manually if needed:
   ```powershell
   New-NetFirewallRule -Name "OpenSSH-Server-In-TCP" -Description "Inbound rule for SSH" -Protocol TCP -LocalPort 22 -Action Allow
   ```

### AnyDesk ID Not Retrieved
**Problem**: System cannot retrieve AnyDesk ID.

**Diagnostic Steps**:
1. Check if AnyDesk is properly installed: `Test-Path "${env:ProgramFiles}\AnyDesk\AnyDesk.exe"`
2. Test ID retrieval manually: `& "${env:ProgramFiles}\AnyDesk\AnyDesk.exe" --get-id`
3. Check configuration files:
   - `$env:AppData\AnyDesk\user.conf`
   - `$env:ProgramData\AnyDesk\service.conf`

**Solutions**:
1. Restart AnyDesk service
2. Reinstall AnyDesk
3. Check if the system is properly connected to the internet (required for ID assignment)

## Configuration Issues

### Incorrect Settings Applied
**Problem**: Settings from config file are not applied correctly.

**Solutions**:
1. Verify JSON format in `config/settings.json`
2. Check file permissions and location
3. Ensure the path is correct in deployment scripts

### Notification Methods Not Working
**Problem**: Notifications (Telegram, email, etc.) are not sent.

**Diagnostic Steps**:
1. Check configuration values in `settings.json`
2. Test connectivity to notification services
3. Review logs for error messages

**Solutions**:
1. Verify API tokens, keys, and endpoints
2. Check network connectivity and firewall settings
3. Test notification methods individually

## Monitoring and Registration Issues

### Computer Not Registering
**Problem**: Computer fails to register in the system.

**Diagnostic Steps**:
1. Check if registry database exists: `$env:ProgramData\RemoteAdminToolkit\registry.db`
2. Review registration logs
3. Test API connectivity if using central server

**Solutions**:
1. Run registration script manually: `python .\scripts\register_computer.py`
2. Verify network connectivity to API endpoint
3. Check registry permissions

### Scheduled Task Not Running
**Problem**: Monitoring scheduled task fails to execute.

**Diagnostic Steps**:
1. Check task status: `Get-ScheduledTask -TaskName "RemoteAdminToolkit-Monitor"`
2. Review task history in Task Scheduler
3. Check script path and permissions

**Solutions**:
1. Recreate the scheduled task
2. Ensure script paths are correct
3. Verify the task runs with appropriate permissions

## Performance and Resource Issues

### High Resource Usage
**Problem**: Toolkit components using excessive system resources.

**Solutions**:
1. Adjust monitoring frequency
2. Check for multiple instances running
3. Review scheduled tasks for duplicates

### System Slowdown
**Problem**: System performance degraded after installation.

**Solutions**:
1. Verify services are running efficiently
2. Check for any background processes
3. Monitor resource usage with Task Manager

## Security-Related Issues

### Authentication Problems
**Problem**: Cannot authenticate via SSH or AnyDesk.

**For SSH**:
1. Verify key-based authentication is set up correctly
2. Check SSH configuration file permissions
3. Ensure proper key formats are used

**For AnyDesk**:
1. Check password in secure storage location
2. Verify unattended access settings
3. Test with different authentication methods

### Permission Errors
**Problem**: Access denied or permission-related errors.

**Solutions**:
1. Ensure scripts run with Administrator privileges
2. Check file and registry permissions
3. Verify user account access levels

## Log File Analysis

### Important Log Locations
- Deployment logs: `$env:ProgramData\RemoteAdminToolkit\Logs\deployment_*.log`
- Monitoring logs: `$env:ProgramData\RemoteAdminToolkit\Logs\monitor_*.log`
- Registration logs: `$env:ProgramData\RemoteAdminToolkit\Registration\registration_log.csv`

### Common Log Messages
- **INFO**: Normal operation messages
- **WARNING**: Non-critical issues that may need attention
- **ERROR**: Critical failures requiring immediate attention
- **SUCCESS**: Successful operations

## Recovery Procedures

### Complete Reinstallation
If the system is severely compromised:

1. Stop all services:
   ```powershell
   Stop-Service AnyDesk -ErrorAction SilentlyContinue
   Stop-Service sshd -ErrorAction SilentlyContinue
   ```

2. Remove scheduled tasks:
   ```powershell
   Unregister-ScheduledTask -TaskName "RemoteAdminToolkit-Monitor" -Confirm:$false -ErrorAction SilentlyContinue
   ```

3. Clean up files:
   ```powershell
   Remove-Item "$env:ProgramData\RemoteAdminToolkit" -Recurse -Force -ErrorAction SilentlyContinue
   Remove-Item "$env:TEMP\RemoteAdminToolkit" -Recurse -Force -ErrorAction SilentlyContinue
   ```

4. Reinstall using the deployment script

### Partial Recovery
For specific component failures:

1. Identify the failing component
2. Address the specific issue
3. Restart the affected services
4. Verify functionality

## Support Information

### When to Contact Support
- Persistent installation failures
- Security-related concerns
- Data corruption issues
- Complex configuration problems

### Information to Provide
- Operating system version
- PowerShell version
- Error messages and codes
- Relevant log file excerpts
- Steps already taken to resolve the issue