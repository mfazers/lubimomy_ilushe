#!/usr/bin/env python3
"""
Send AnyDesk ID Script
Sends the AnyDesk ID to administrator via multiple methods
Author: System Administrator
Version: 1.0
"""

import json
import sys
import os
import platform
import subprocess
import socket
import requests
import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from datetime import datetime
import psutil  # pip install psutil
import requests  # pip install requests


def get_system_info():
    """Collect comprehensive system information"""
    info = {
        'hostname': socket.gethostname(),
        'os_name': platform.system(),
        'os_version': platform.version(),
        'os_release': platform.release(),
        'architecture': platform.machine(),
        'processor': platform.processor(),
        'cpu_count': psutil.cpu_count(logical=True),
        'memory_total': round(psutil.virtual_memory().total / (1024**3), 2),  # in GB
        'mac_address': ':'.join(['{:02x}'.format((uuid.getnode() >> elements) & 0xff) 
                                for elements in range(0,2*6,2)][::-1]) if 'uuid' in globals() else "unknown",
        'timestamp': datetime.now().strftime('%Y-%m-%d %H:%M:%S')
    }
    
    # Get network interfaces
    try:
        import uuid
        info['mac_address'] = ':'.join(['{:02x}'.format((uuid.getnode() >> elements) & 0xff) 
                                      for elements in range(0,2*6,2)][::-1])
    except ImportError:
        pass
    
    # Get IP addresses
    ip_list = []
    for interface, addrs in psutil.net_if_addrs().items():
        for addr in addrs:
            if addr.family == socket.AF_INET and not addr.address.startswith("127."):
                ip_list.append(addr.address)
    info['ip_addresses'] = ', '.join(ip_list)
    
    return info


def get_anydesk_id():
    """Get AnyDesk ID from various sources"""
    # Try to read from temp file first
    temp_file = os.path.join(os.environ.get('TEMP', '/tmp'), 'RemoteAdminToolkit', 'anydesk_id.txt')
    if os.path.exists(temp_file):
        try:
            with open(temp_file, 'r') as f:
                id_content = f.read().strip()
                if id_content.isdigit() and len(id_content) == 9:
                    return id_content
        except Exception as e:
            print(f"Error reading temp file: {e}")
    
    # Fallback: Try to get from PowerShell script
    try:
        result = subprocess.run([
            'powershell', '-ExecutionPolicy', 'Bypass', 
            '-File', os.path.join(os.path.dirname(__file__), 'get_anydesk_id.ps1')
        ], capture_output=True, text=True, timeout=30)
        
        if result.returncode == 0:
            # Extract ID from output (look for 9-digit number)
            import re
            matches = re.findall(r'\b\d{9}\b', result.stdout)
            if matches:
                return matches[0]
    except Exception as e:
        print(f"Error running PowerShell script: {e}")
    
    return None


def send_via_telegram(bot_token, chat_id, message):
    """Send message via Telegram Bot API"""
    try:
        url = f"https://api.telegram.org/bot{bot_token}/sendMessage"
        payload = {
            'chat_id': chat_id,
            'text': message,
            'parse_mode': 'Markdown'
        }
        response = requests.post(url, data=payload)
        return response.status_code == 200
    except Exception as e:
        print(f"Error sending via Telegram: {e}")
        return False


def send_via_discord(webhook_url, message):
    """Send message via Discord webhook"""
    try:
        payload = {'content': message}
        response = requests.post(webhook_url, json=payload)
        return response.status_code in [200, 204]
    except Exception as e:
        print(f"Error sending via Discord: {e}")
        return False


def send_via_email(smtp_server, smtp_port, username, password, sender, recipient, subject, body):
    """Send message via email"""
    try:
        msg = MIMEMultipart()
        msg['From'] = sender
        msg['To'] = recipient
        msg['Subject'] = subject
        
        msg.attach(MIMEText(body, 'plain'))
        
        server = smtplib.SMTP(smtp_server, smtp_port)
        server.starttls()
        server.login(username, password)
        text = msg.as_string()
        server.sendmail(sender, recipient, text)
        server.quit()
        return True
    except Exception as e:
        print(f"Error sending email: {e}")
        return False


def send_via_http_api(api_url, data, headers=None):
    """Send data via HTTP API"""
    try:
        if headers is None:
            headers = {'Content-Type': 'application/json'}
        response = requests.post(api_url, json=data, headers=headers)
        return response.status_code in [200, 201]
    except Exception as e:
        print(f"Error sending via HTTP API: {e}")
        return False


def log_to_file(data, log_file_path):
    """Log data to a local file"""
    try:
        log_dir = os.path.dirname(log_file_path)
        if not os.path.exists(log_dir):
            os.makedirs(log_dir)
        
        with open(log_file_path, 'a') as f:
            f.write(f"{data['timestamp']},{data['hostname']},{data['anydesk_id']},{data['ip_addresses']}\n")
        return True
    except Exception as e:
        print(f"Error writing to log file: {e}")
        return False


def load_config(config_path="../config/settings.json"):
    """Load configuration from JSON file"""
    config_file = os.path.join(os.path.dirname(__file__), config_path)
    if os.path.exists(config_file):
        try:
            with open(config_file, 'r') as f:
                return json.load(f)
        except Exception as e:
            print(f"Error loading config: {e}")
    return {}


def main():
    print("Remote Admin Toolkit - Send AnyDesk ID")
    print("=" * 40)
    
    # Load configuration
    config = load_config()
    
    # Get AnyDesk ID
    anydesk_id = get_anydesk_id()
    if not anydesk_id:
        print("Error: Could not retrieve AnyDesk ID")
        sys.exit(1)
    
    print(f"AnyDesk ID: {anydesk_id}")
    
    # Get system information
    system_info = get_system_info()
    system_info['anydesk_id'] = anydesk_id
    
    # Format message for different channels
    telegram_message = f"""🖥️ New Computer Registered:
Hostname: {system_info['hostname']}
AnyDesk ID: {anydesk_id}
IP Addresses: {system_info['ip_addresses']}
OS: {system_info['os_name']} {system_info['os_release']}
Time: {system_info['timestamp']}"""
    
    discord_message = f"🖥️ New Computer Registered:\nHostname: {system_info['hostname']}\nAnyDesk ID: {anydesk_id}\nIP Addresses: {system_info['ip_addresses']}"
    
    email_body = f"""New computer registered in remote administration system:

Hostname: {system_info['hostname']}
AnyDesk ID: {anydesk_id}
IP Addresses: {system_info['ip_addresses']}
OS Version: {system_info['os_name']} {system_info['os_version']}
Architecture: {system_info['architecture']}
Processor: {system_info['processor']}
Memory: {system_info['memory_total']} GB
Registration Time: {system_info['timestamp']}
"""
    
    success_methods = []
    
    # Send via Telegram (if configured)
    if config.get('telegram_bot_token') and config.get('telegram_chat_id'):
        success = send_via_telegram(
            config['telegram_bot_token'],
            config['telegram_chat_id'],
            telegram_message
        )
        if success:
            success_methods.append('Telegram')
    
    # Send via Discord (if configured)
    if config.get('discord_webhook_url'):
        success = send_via_discord(
            config['discord_webhook_url'],
            discord_message
        )
        if success:
            success_methods.append('Discord')
    
    # Send via Email (if configured)
    if (config.get('smtp_server') and config.get('email_recipient')):
        success = send_via_email(
            config.get('smtp_server', 'localhost'),
            config.get('smtp_port', 587),
            config.get('smtp_username', ''),
            config.get('smtp_password', ''),
            config.get('email_sender', f'admin@{system_info["hostname"]}.local'),
            config['email_recipient'],
            f"New Computer Registration: {system_info['hostname']}",
            email_body
        )
        if success:
            success_methods.append('Email')
    
    # Send via HTTP API (if configured)
    if config.get('api_url'):
        success = send_via_http_api(
            config['api_url'],
            system_info,
            config.get('api_headers')
        )
        if success:
            success_methods.append('HTTP API')
    
    # Log to local file
    log_file = os.path.join(os.environ.get('PROGRAMDATA', '/var/log'), 'RemoteAdminToolkit', 'registration_log.csv')
    log_success = log_to_file(system_info, log_file)
    if log_success:
        success_methods.append('Local File')
    
    print(f"\nRegistration completed using methods: {', '.join(success_methods)}")
    print(f"System information:")
    print(f"  - Hostname: {system_info['hostname']}")
    print(f"  - AnyDesk ID: {anydesk_id}")
    print(f"  - IP Addresses: {system_info['ip_addresses']}")


if __name__ == "__main__":
    main()