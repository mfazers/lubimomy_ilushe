#!/usr/bin/env python3
"""
Register Computer in Central System
Registers the computer in the central database with all system information
Author: System Administrator
Version: 1.0
"""

import json
import sys
import os
import platform
import subprocess
import socket
import sqlite3
import hashlib
import uuid
from datetime import datetime
import psutil  # pip install psutil
import requests  # pip install requests


class ComputerRegistrar:
    def __init__(self, config_path="../config/settings.json"):
        self.config = self.load_config(config_path)
        self.data_dir = os.path.join(os.environ.get('PROGRAMDATA', '/var'), 'RemoteAdminToolkit')
        self.db_path = os.path.join(self.data_dir, 'registry.db')
        
        # Ensure data directory exists
        os.makedirs(self.data_dir, exist_ok=True)
        
        # Initialize database
        self.init_database()
    
    def load_config(self, config_path):
        """Load configuration from JSON file"""
        config_file = os.path.join(os.path.dirname(__file__), config_path)
        if os.path.exists(config_file):
            try:
                with open(config_file, 'r') as f:
                    return json.load(f)
            except Exception as e:
                print(f"Error loading config: {e}")
        return {}
    
    def init_database(self):
        """Initialize the SQLite database"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        # Create computers table
        cursor.execute('''
            CREATE TABLE IF NOT EXISTS computers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                hostname TEXT UNIQUE NOT NULL,
                anydesk_id TEXT,
                mac_address TEXT,
                ip_addresses TEXT,
                os_name TEXT,
                os_version TEXT,
                os_build TEXT,
                processor TEXT,
                memory_gb REAL,
                disk_size_gb REAL,
                manufacturer TEXT,
                model TEXT,
                registration_date TEXT,
                last_checkin TEXT,
                status TEXT DEFAULT 'active',
                unique_identifier TEXT UNIQUE
            )
        ''')
        
        # Create connection history table
        cursor.execute('''
            CREATE TABLE IF NOT EXISTS connection_history (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                computer_id INTEGER,
                connected_at TEXT,
                disconnected_at TEXT,
                remote_ip TEXT,
                FOREIGN KEY (computer_id) REFERENCES computers (id)
            )
        ''')
        
        conn.commit()
        conn.close()
    
    def get_system_info(self):
        """Collect comprehensive system information"""
        info = {
            'hostname': socket.gethostname(),
            'os_name': platform.system(),
            'os_version': platform.version(),
            'os_release': platform.release(),
            'architecture': platform.machine(),
            'processor': platform.processor(),
            'cpu_count': psutil.cpu_count(logical=True),
            'memory_gb': round(psutil.virtual_memory().total / (1024**3), 2),
            'timestamp': datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        }
        
        # Get MAC address
        try:
            import uuid
            mac_int = uuid.getnode()
            info['mac_address'] = ':'.join(['{:02x}'.format((mac_int >> elements) & 0xff) 
                                          for elements in range(0,2*6,2)][::-1])
        except ImportError:
            info['mac_address'] = "unknown"
        
        # Get IP addresses
        ip_list = []
        for interface, addrs in psutil.net_if_addrs().items():
            for addr in addrs:
                if addr.family == socket.AF_INET and not addr.address.startswith("127."):
                    ip_list.append(addr.address)
        info['ip_addresses'] = ', '.join(ip_list)
        
        # Get disk size (C: drive on Windows)
        try:
            disk_usage = psutil.disk_usage('C:\\' if os.name == 'nt' else '/')
            info['disk_size_gb'] = round(disk_usage.total / (1024**3), 2)
        except:
            info['disk_size_gb'] = 0  # fallback value
        
        # Get hardware info on Windows
        if os.name == 'nt':
            try:
                # Use wmic to get system information
                result = subprocess.run(['wmic', 'computersystem', 'get', 'manufacturer,model', '/format:value'], 
                                      capture_output=True, text=True, timeout=10)
                if result.returncode == 0:
                    lines = result.stdout.strip().split('\n')
                    for line in lines:
                        if line.startswith('Manufacturer='):
                            info['manufacturer'] = line.split('=', 1)[1].strip()
                        elif line.startswith('Model='):
                            info['model'] = line.split('=', 1)[1].strip()
            except:
                info['manufacturer'] = 'Unknown'
                info['model'] = 'Unknown'
        else:
            info['manufacturer'] = 'Unknown'
            info['model'] = 'Unknown'
        
        # Generate unique identifier based on hardware characteristics
        unique_str = f"{info['hostname']}{info['mac_address']}{info['processor'][:10]}"
        info['unique_identifier'] = hashlib.sha256(unique_str.encode()).hexdigest()[:16]
        
        return info
    
    def get_anydesk_id(self):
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
    
    def register_locally(self, system_info):
        """Register computer in local database"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        try:
            cursor.execute('''
                INSERT OR REPLACE INTO computers (
                    hostname, anydesk_id, mac_address, ip_addresses, 
                    os_name, os_version, os_build, processor, memory_gb, 
                    disk_size_gb, manufacturer, model, registration_date, 
                    last_checkin, status, unique_identifier
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ''', (
                system_info['hostname'],
                system_info.get('anydesk_id'),
                system_info['mac_address'],
                system_info['ip_addresses'],
                system_info['os_name'],
                system_info['os_version'],
                system_info['os_release'],
                system_info['processor'],
                system_info['memory_gb'],
                system_info['disk_size_gb'],
                system_info['manufacturer'],
                system_info['model'],
                system_info['timestamp'],
                system_info['timestamp'],
                'active',
                system_info['unique_identifier']
            ))
            
            conn.commit()
            computer_id = cursor.lastrowid
            print(f"Computer registered locally with ID: {computer_id}")
            return True
        except sqlite3.Error as e:
            print(f"Database error during local registration: {e}")
            return False
        finally:
            conn.close()
    
    def register_central(self, system_info):
        """Register computer in central system via HTTP API"""
        api_url = self.config.get('api_url')
        if not api_url:
            print("No central API URL configured, skipping central registration")
            return True
        
        headers = self.config.get('api_headers', {})
        if 'Content-Type' not in headers:
            headers['Content-Type'] = 'application/json'
        
        try:
            response = requests.post(api_url, json=system_info, headers=headers, timeout=30)
            if response.status_code in [200, 201]:
                print("Computer registered in central system successfully")
                return True
            else:
                print(f"Central registration failed with status {response.status_code}: {response.text}")
                return False
        except requests.exceptions.RequestException as e:
            print(f"Error connecting to central registration API: {e}")
            return False
    
    def update_status(self, status='active'):
        """Update the status of the computer"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        try:
            cursor.execute('''
                UPDATE computers 
                SET last_checkin = ?, status = ? 
                WHERE hostname = ?
            ''', (datetime.now().strftime('%Y-%m-%d %H:%M:%S'), status, socket.gethostname()))
            
            conn.commit()
            return True
        except sqlite3.Error as e:
            print(f"Database error updating status: {e}")
            return False
        finally:
            conn.close()
    
    def run_registration(self):
        """Main registration process"""
        print("Remote Admin Toolkit - Computer Registration")
        print("=" * 50)
        
        # Get system information
        system_info = self.get_system_info()
        
        # Get AnyDesk ID
        anydesk_id = self.get_anydesk_id()
        if anydesk_id:
            system_info['anydesk_id'] = anydesk_id
            print(f"AnyDesk ID: {anydesk_id}")
        else:
            print("Warning: Could not retrieve AnyDesk ID")
        
        # Register locally
        local_success = self.register_locally(system_info)
        
        # Register centrally
        central_success = self.register_central(system_info)
        
        # Update status
        self.update_status()
        
        print("\nRegistration Summary:")
        print(f"  - Hostname: {system_info['hostname']}")
        print(f"  - MAC Address: {system_info['mac_address']}")
        print(f"  - IP Addresses: {system_info['ip_addresses']}")
        print(f"  - OS: {system_info['os_name']} {system_info['os_release']}")
        print(f"  - Memory: {system_info['memory_gb']} GB")
        print(f"  - Local Registration: {'Success' if local_success else 'Failed'}")
        print(f"  - Central Registration: {'Success' if central_success else 'Failed'}")
        print(f"  - Database Location: {self.db_path}")
        
        return local_success and central_success


def main():
    registrar = ComputerRegistrar()
    success = registrar.run_registration()
    
    if success:
        print("\nComputer registration completed successfully!")
        sys.exit(0)
    else:
        print("\nComputer registration completed with errors!")
        sys.exit(1)


if __name__ == "__main__":
    main()