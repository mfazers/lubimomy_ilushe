# Remote Admin Toolkit - User Manual

## Overview
The Remote Admin Toolkit is a comprehensive solution for remote administration of Windows systems. It combines AnyDesk for visual access and SSH for command-line access, with automated registration and monitoring capabilities.

## System Components

### 1. AnyDesk Configuration
- **Automatic Installation**: AnyDesk is installed silently without user interaction
- **Service Mode**: Runs as a Windows service for unattended access
- **Security**: Configured with randomly generated passwords
- **ID Retrieval**: Automatically detects and reports the AnyDesk ID

### 2. SSH Server Configuration
- **OpenSSH Server**: Uses Windows' built-in OpenSSH server
- **Security**: Password authentication disabled, key-based authentication recommended
- **Firewall**: Automatically configures firewall rules
- **Monitoring**: Service status is continuously monitored

### 3. Registration System
- **Local Database**: SQLite database for local computer registry
- **Central API**: Optional central server for enterprise management
- **Status Tracking**: Monitors computer availability and status
- **Notifications**: Multiple methods to report AnyDesk IDs

## Usage Instructions

### For Administrators

#### Initial Setup
1. Configure `config/settings.json` with your notification preferences
2. Prepare your deployment environment
3. Run `main_deploy.ps1` on target systems with administrator privileges

#### Managing Registered Computers
- **Central Dashboard**: Access the web interface at `http://your-server:5000/`
- **API Access**: Use REST API endpoints for programmatic management
- **Status Monitoring**: Real-time status updates for all registered systems

#### Notification Methods
The system supports multiple notification channels:

1. **Telegram Bot**
   - Create a bot using BotFather
   - Add bot token and chat ID to configuration
   - Receive instant notifications when computers register

2. **Discord Webhook**
   - Create a webhook in your Discord server
   - Add webhook URL to configuration
   - Get notifications in your Discord channel

3. **Email Notifications**
   - Configure SMTP settings in the configuration file
   - Receive detailed registration emails

4. **HTTP API**
   - Connect to your central server
   - Store registration data in a central database

### For End Users

#### What Happens During Installation
When the deployment script runs:
1. AnyDesk is downloaded and installed silently
2. SSH server is enabled and configured
3. Security settings are applied
4. The system registers itself with administrators
5. Monitoring begins automatically

#### System Impact
- **Performance**: Minimal impact on system resources
- **Security**: Enhanced security through proper configuration
- **Autonomy**: System operates independently after installation

## Configuration Details

### settings.json Options
```json
{
  "telegram_bot_token": "YOUR_TELEGRAM_BOT_TOKEN",
  "telegram_chat_id": "YOUR_CHAT_ID",
  "smtp_server": "smtp.company.com",
  "smtp_port": 587,
  "api_url": "https://yourserver.com/api/register",
  "anydesk_settings": {
    "unattended_access": true,
    "security_level": "standard"
  },
  "ssh_settings": {
    "password_authentication": false,
    "pubkey_authentication": true
  }
}
```

### Security Considerations
- AnyDesk passwords are randomly generated and stored securely
- SSH password authentication is disabled by default
- Only necessary firewall ports are opened
- Administrative access is restricted to authorized users

## Remote Access Methods

### AnyDesk Access
1. Obtain the AnyDesk ID from notifications or logs
2. Launch AnyDesk on your computer
3. Enter the target computer's AnyDesk ID
4. Enter the password when prompted (stored securely on target system)

### SSH Access
1. Use an SSH client (like PuTTY on Windows or built-in client on Linux/Mac)
2. Connect to the target computer's IP address on port 22
3. Authenticate using SSH keys (password authentication is disabled)

## Monitoring and Maintenance

### Scheduled Tasks
The system creates a monitoring task that runs twice daily to:
- Verify AnyDesk service is running
- Ensure SSH service is operational
- Check system resources
- Update computer status

### Log Files
Important events are logged to:
- `$env:ProgramData\RemoteAdminToolkit\Logs\` - General logs
- `$env:ProgramData\RemoteAdminToolkit\Logs\monitor_*.log` - Monitoring logs
- `$env:ProgramData\RemoteAdminToolkit\Registration\` - Registration logs

### Database Storage
Local registry information is stored in:
- `$env:ProgramData\RemoteAdminToolkit\registry.db` - SQLite database

## Troubleshooting

### Common Issues

#### AnyDesk Service Not Running
- Check if the service is enabled: `Get-Service AnyDesk`
- Start manually: `Start-Service AnyDesk`
- Check installation in Program Files

#### SSH Connection Failing
- Verify SSH service is running: `Get-Service sshd`
- Check firewall settings
- Ensure you're using key-based authentication

#### AnyDesk ID Not Reported
- Check the temporary file: `$env:TEMP\RemoteAdminToolkit\anydesk_id.txt`
- Run the ID retrieval script manually: `Get-AnyDeskId.ps1`
- Verify AnyDesk is properly installed

#### Registration Failure
- Check network connectivity
- Verify API endpoint if using central server
- Review log files for error details

### Diagnostic Commands
- Check all services: `Get-Service AnyDesk, sshd`
- View recent logs: `Get-ChildItem "$env:ProgramData\RemoteAdminToolkit\Logs" -Filter "*.log"`
- Test AnyDesk ID retrieval: `& "${env:ProgramFiles}\AnyDesk\AnyDesk.exe" --get-id`

## Advanced Features

### API Endpoints
When using the central server, these endpoints are available:
- `GET /api/computers` - List all registered computers
- `GET /api/computer/{id}` - Get specific computer details
- `POST /api/register` - Register a new computer
- `POST /api/status/{id}` - Update computer status

### Custom Scripts
The system can be extended with custom PowerShell and Python scripts in the `scripts` directory to perform specialized tasks or integrate with existing infrastructure.

## Maintenance Tasks

### Regular Maintenance
- Monitor system logs for errors
- Update AnyDesk when new versions are released
- Review registered computers periodically
- Check notification systems are functioning

### Backup and Recovery
- Backup the registry database regularly
- Maintain copies of SSH host keys if needed
- Document administrator access procedures