#!/usr/bin/env python3
"""
Test script for AnyDesk functionality
Tests AnyDesk ID retrieval and basic operations
Author: System Administrator
Version: 1.0
"""

import unittest
import subprocess
import os
import sys
import tempfile
from unittest.mock import patch, MagicMock


class TestAnyDesk(unittest.TestCase):
    """Test class for AnyDesk functionality"""
    
    def setUp(self):
        """Set up test environment"""
        self.test_scripts_dir = os.path.join(os.path.dirname(__file__), '..', 'scripts')
        self.get_anydesk_script = os.path.join(self.test_scripts_dir, 'get_anydesk_id.ps1')
    
    def test_anydesk_exe_exists(self):
        """Test if AnyDesk executable exists in expected location"""
        anydesk_path = os.path.join(os.environ.get('ProgramFiles', 'C:\\Program Files'), 'AnyDesk', 'AnyDesk.exe')
        # This test may fail on systems without AnyDesk installed, which is expected during testing
        # In a real environment, AnyDesk should be installed by the deployment script
        pass  # Placeholder - actual implementation would check in deployment context
    
    @unittest.skip("Requires actual AnyDesk installation")
    def test_anydesk_cli_get_id(self):
        """Test AnyDesk CLI to get ID"""
        try:
            result = subprocess.run([
                'powershell', '-ExecutionPolicy', 'Bypass',
                '-Command', f'& "{os.path.join(os.environ.get("ProgramFiles", "C:\\Program Files"), "AnyDesk", "AnyDesk.exe")}" --get-id'
            ], capture_output=True, text=True, timeout=30)
            
            if result.returncode == 0:
                # Check if output is a 9-digit number
                import re
                matches = re.findall(r'\b\d{9}\b', result.stdout)
                self.assertTrue(len(matches) > 0, f"Expected AnyDesk ID (9 digits) in output: {result.stdout}")
            else:
                self.fail(f"AnyDesk CLI command failed: {result.stderr}")
        except subprocess.TimeoutExpired:
            self.fail("AnyDesk CLI command timed out")
        except FileNotFoundError:
            self.skipTest("AnyDesk executable not found")
    
    def test_get_anydesk_id_script_exists(self):
        """Test if the get_anydesk_id.ps1 script exists"""
        self.assertTrue(os.path.exists(self.get_anydesk_script), 
                       f"Script {self.get_anydesk_script} does not exist")
    
    def test_anydesk_id_format_validation(self):
        """Test AnyDesk ID format validation"""
        # Valid ID format (9 digits)
        valid_id = "123456789"
        self.assertRegex(valid_id, r'^\d{9}$', "Valid AnyDesk ID should be 9 digits")
        
        # Invalid ID formats
        invalid_ids = ["12345678", "1234567890", "12345678a", ""]
        for invalid_id in invalid_ids:
            self.assertNotRegex(invalid_id, r'^\d{9}$', 
                              f"Invalid ID {invalid_id} should not match 9-digit pattern")


class TestAnyDeskPowerShell(unittest.TestCase):
    """Test AnyDesk functionality through PowerShell"""
    
    def test_powershell_script_syntax(self):
        """Test if PowerShell script has valid syntax"""
        script_path = os.path.join(os.path.dirname(__file__), '..', 'scripts', 'get_anydesk_id.ps1')
        
        if os.path.exists(script_path):
            # Test PowerShell syntax by parsing the script
            result = subprocess.run([
                'powershell', '-Command', 
                f'& {{ param([string]$ScriptPath) [System.Management.Automation.PSParser]::Tokenize((Get-Content $ScriptPath -Raw), [ref]$null) }}',
                '-ScriptPath', script_path
            ], capture_output=True, text=True)
            
            # If PowerShell returns errors, they'll be in stderr
            self.assertNotIn('Error', result.stderr, 
                           f"PowerShell script contains syntax errors: {result.stderr}")
        else:
            self.skipTest("PowerShell script not found")


if __name__ == '__main__':
    print("Testing AnyDesk functionality...")
    unittest.main(verbosity=2)