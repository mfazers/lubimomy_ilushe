# Remote Admin Toolkit

A comprehensive solution for remote administration of Windows systems using AnyDesk for visual access and SSH for command-line access, with automated setup and centralized management.

## Features

### AnyDesk Management
- Automatic installation and configuration
- Service mode setup for unattended access
- Security configuration with random passwords
- AnyDesk ID retrieval and reporting

### SSH Server Configuration
- OpenSSH Server installation and setup
- Secure configuration with key-based authentication
- Firewall rule configuration
- Service monitoring

### Centralized Registration
- Automatic computer registration
- Multiple notification methods (Telegram, Discord, Email, HTTP API)
- Local and central database storage
- Web dashboard for management

### Monitoring
- Scheduled task for service monitoring
- System resource monitoring
- Status tracking and reporting
- AnyDesk ID change detection

## Project Structure

```
remote-admin-toolkit/
├── deploy/
│   ├── main_deploy.ps1          # Main deployment script
│   ├── requirements.txt         # Python dependencies
│   └── install_anydesk.ps1      # AnyDesk installation script
├── scripts/
│   ├── get_anydesk_id.ps1       # Get AnyDesk ID
│   ├── send_id.py              # Send ID to admin
│   ├── register_computer.py     # Register computer
│   └── monitor.ps1             # Monitoring script
├── config/
│   ├── settings.json           # Main configuration
│   └── anydesk_settings.conf   # AnyDesk configuration template
├── server/
│   └── api.py                 # Central server API
├── docs/
│   ├── INSTALL.md             # Installation guide
│   ├── MANUAL.md              # User manual
│   └── TROUBLESHOOTING.md     # Troubleshooting guide
└── tests/
    ├── test_anydesk.py        # AnyDesk tests
    ├── test_ssh.py            # SSH tests
    └── test_api.py            # API tests
```

## Installation

### Prerequisites
- Windows 10/11 (64-bit)
- Administrator privileges
- PowerShell 5.1+
- Internet connection

### Quick Start

1. **Configure settings**:
   ```bash
   # Edit config/settings.json with your preferences
   # Set up Telegram bot, SMTP settings, API endpoints, etc.
   ```

2. **Run deployment script**:
   ```powershell
   # Run as Administrator
   cd deploy
   .\main_deploy.ps1
   ```

3. **Verify installation**:
   - Check services: `Get-Service AnyDesk, sshd`
   - Review logs: `$env:ProgramData\RemoteAdminToolkit\Logs`
   - Confirm notifications received

## Configuration

The system supports multiple configuration methods:

### Notification Methods
- **Telegram Bot**: For instant messaging notifications
- **Discord Webhook**: For team communication
- **Email**: For formal notifications
- **HTTP API**: For central server integration
- **Local File**: For isolated networks

### Security Settings
- AnyDesk passwords are randomly generated
- SSH password authentication is disabled by default
- Only necessary firewall ports are opened
- Service accounts run with minimal required privileges

## Usage

### Remote Access
1. **AnyDesk**: Use the reported AnyDesk ID to connect visually
2. **SSH**: Connect using standard SSH clients on port 22

### Management Dashboard
Access the web interface at `http://your-server:5000/` to:
- View all registered computers
- Check status and availability
- Access connection information
- Monitor system health

## API Endpoints

When using the central server:

- `POST /api/register` - Register a new computer
- `GET /api/computers` - List all computers
- `GET /api/computer/{id}` - Get specific computer details
- `POST /api/status/{id}` - Update computer status

## Security

### Default Security Measures
- AnyDesk configured with secure passwords
- SSH with key-based authentication only
- Minimal firewall exposure
- Service isolation and restricted permissions

### Recommended Security Practices
- Use strong SSH key pairs
- Regularly update AnyDesk
- Monitor access logs
- Implement network segmentation

## Support

For issues and questions, refer to:
- [Troubleshooting Guide](docs/TROUBLESHOOTING.md)
- [User Manual](docs/MANUAL.md)
- [Installation Guide](docs/INSTALL.md)

## License

This project is available for use under the terms specified in the license agreement.