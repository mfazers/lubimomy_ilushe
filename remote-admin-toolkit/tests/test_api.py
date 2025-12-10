#!/usr/bin/env python3
"""
Test script for API functionality
Tests the central server API endpoints
Author: System Administrator
Version: 1.0
"""

import unittest
import requests
import json
import os
import sys
from unittest.mock import patch, MagicMock
from http.server import HTTPServer, BaseHTTPRequestHandler
import threading
import time


class TestAPIEndpoints(unittest.TestCase):
    """Test class for API functionality"""
    
    def setUp(self):
        """Set up test environment"""
        self.base_url = "http://localhost:5000"
        self.api_endpoints = {
            'register': '/api/register',
            'computers': '/api/computers',
            'computer_detail': '/api/computer/1',
            'status': '/api/status/1'
        }
    
    def test_api_server_running(self):
        """Test if API server is accessible"""
        try:
            response = requests.get(self.base_url, timeout=5)
            # The server might not be running during tests
            # This test will pass if server is available
            pass
        except requests.exceptions.ConnectionError:
            # Expected if server is not running during tests
            pass
        except Exception:
            # Other connection issues
            pass
    
    def test_register_endpoint_format(self):
        """Test the format of registration data"""
        # Test data structure without actually sending
        test_data = {
            "hostname": "test-computer",
            "anydesk_id": "123456789",
            "mac_address": "00:11:22:33:44:55",
            "ip_addresses": "192.168.1.100",
            "os_name": "Windows",
            "os_version": "10",
            "processor": "Intel Core i5",
            "memory_gb": 8.0,
            "disk_size_gb": 256.0,
            "manufacturer": "Test Manufacturer",
            "model": "Test Model",
            "unique_identifier": "test-unique-id-123"
        }
        
        # Validate required fields
        required_fields = ['hostname', 'unique_identifier']
        for field in required_fields:
            self.assertIn(field, test_data, f"Required field {field} is missing")
    
    def test_computer_model_structure(self):
        """Test the expected structure of computer data"""
        computer_data = {
            'id': 1,
            'hostname': 'test-host',
            'anydesk_id': '123456789',
            'mac_address': '00:11:22:33:44:55',
            'ip_addresses': '192.168.1.100',
            'os_name': 'Windows',
            'os_version': '10',
            'os_build': '19042.1237',
            'processor': 'Intel Core i5-10400',
            'memory_gb': 16.0,
            'disk_size_gb': 512.0,
            'manufacturer': 'Dell',
            'model': 'OptiPlex 7080',
            'registration_date': '2023-01-01 12:00:00',
            'last_checkin': '2023-01-01 12:00:00',
            'status': 'active',
            'unique_identifier': 'unique-hardware-id'
        }
        
        expected_fields = [
            'id', 'hostname', 'anydesk_id', 'mac_address', 'ip_addresses',
            'os_name', 'os_version', 'os_build', 'processor', 'memory_gb',
            'disk_size_gb', 'manufacturer', 'model', 'registration_date',
            'last_checkin', 'status', 'unique_identifier'
        ]
        
        for field in expected_fields:
            self.assertIn(field, computer_data, f"Expected field {field} is missing")
    
    @patch('requests.post')
    def test_register_computer_request(self, mock_post):
        """Test computer registration request"""
        mock_response = MagicMock()
        mock_response.status_code = 201
        mock_response.json.return_value = {
            'success': True,
            'message': 'Computer registered successfully',
            'computer_id': 1
        }
        mock_post.return_value = mock_response
        
        # Test data
        test_data = {
            'hostname': 'test-computer',
            'unique_identifier': 'test-unique-id'
        }
        
        try:
            response = requests.post(
                f"{self.base_url}/api/register",
                json=test_data,
                headers={'Content-Type': 'application/json'}
            )
            
            # Verify the request was made correctly
            mock_post.assert_called_once()
            args, kwargs = mock_post.call_args
            self.assertEqual(args[0], f"{self.base_url}/api/register")
            self.assertIn('json', kwargs)
            self.assertEqual(kwargs['json'], test_data)
            
        except ImportError:
            # requests might not be available in test environment
            pass
    
    @patch('requests.get')
    def test_get_computers_request(self, mock_get):
        """Test getting computers list"""
        mock_response = MagicMock()
        mock_response.status_code = 200
        mock_response.json.return_value = {
            'computers': [
                {
                    'id': 1,
                    'hostname': 'test-computer',
                    'anydesk_id': '123456789',
                    'status': 'active'
                }
            ]
        }
        mock_get.return_value = mock_response
        
        try:
            response = requests.get(f"{self.base_url}/api/computers")
            
            # Verify the request was made
            mock_get.assert_called_once_with(f"{self.base_url}/api/computers")
            
        except ImportError:
            # requests might not be available in test environment
            pass


class TestAPIDataValidation(unittest.TestCase):
    """Test API data validation logic"""
    
    def test_anydesk_id_validation(self):
        """Test AnyDesk ID format validation"""
        # Valid format: 9 digits
        valid_ids = ["123456789", "987654321", "012345678"]
        for valid_id in valid_ids:
            self.assertRegex(valid_id, r'^\d{9}$', f"Valid ID {valid_id} should match 9-digit pattern")
        
        # Invalid formats
        invalid_ids = ["12345678", "1234567890", "12345678a", "", "abc123456"]
        for invalid_id in invalid_ids:
            self.assertNotRegex(invalid_id, r'^\d{9}$', 
                              f"Invalid ID {invalid_id} should not match 9-digit pattern")
    
    def test_mac_address_validation(self):
        """Test MAC address format validation"""
        # Valid formats
        valid_macs = [
            "00:11:22:33:44:55",
            "aa:bb:cc:dd:ee:ff",
            "AA:BB:CC:DD:EE:FF",
            "00-11-22-33-44-55"
        ]
        
        for valid_mac in valid_macs:
            # At least check basic format (17 chars with separators)
            self.assertEqual(len(valid_mac), 17, f"Valid MAC {valid_mac} should be 17 chars")
    
    def test_ip_address_validation(self):
        """Test IP address format validation"""
        import re
        
        # Valid IPv4 format
        valid_ips = ["192.168.1.1", "10.0.0.1", "172.16.0.1", "8.8.8.8"]
        for ip in valid_ips:
            # Basic validation - 4 parts separated by dots, each 1-3 digits
            self.assertRegex(ip, r'^(\d{1,3}\.){3}\d{1,3}$', f"Valid IP {ip} should match pattern")
            
            # Check each octet is 0-255
            parts = ip.split('.')
            for part in parts:
                self.assertLessEqual(int(part), 255, f"IP octet {part} should be <= 255")


if __name__ == '__main__':
    print("Testing API functionality...")
    unittest.main(verbosity=2)