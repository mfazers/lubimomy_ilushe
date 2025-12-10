#!/usr/bin/env python3
"""
Test Runner for Remote Admin Toolkit
Executes all test suites to verify functionality
Author: System Administrator
Version: 1.0
"""

import unittest
import sys
import os
from pathlib import Path


def run_all_tests():
    """Run all test suites in the project"""
    print("Remote Admin Toolkit - Test Suite")
    print("=" * 40)
    
    # Discover and run all tests
    test_dir = Path(__file__).parent / 'tests'
    
    if not test_dir.exists():
        print(f"Test directory not found: {test_dir}")
        return False
    
    # Discover all test files
    test_files = list(test_dir.glob('test_*.py'))
    print(f"Found {len(test_files)} test files:")
    for test_file in test_files:
        print(f"  - {test_file.name}")
    
    # Create test suite
    loader = unittest.TestLoader()
    suite = unittest.TestSuite()
    
    # Add all test cases
    for test_file in test_files:
        # Import the test module
        import importlib.util
        spec = importlib.util.spec_from_file_location(test_file.stem, test_file)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        
        # Add tests from the module to the suite
        suite.addTests(loader.loadTestsFromModule(module))
    
    # Run the tests
    print("\nRunning tests...")
    print("-" * 40)
    
    runner = unittest.TextTestRunner(verbosity=2)
    result = runner.run(suite)
    
    print("\n" + "=" * 40)
    print("Test Results Summary:")
    print(f"Tests run: {result.testsRun}")
    print(f"Failures: {len(result.failures)}")
    print(f"Errors: {len(result.errors)}")
    print(f"Success rate: {((result.testsRun - len(result.failures) - len(result.errors)) / result.testsRun * 100):.1f}%")
    
    return result.wasSuccessful()


def run_specific_test_suite(suite_name):
    """Run a specific test suite"""
    print(f"Running {suite_name} tests...")
    
    if suite_name == "anydesk":
        from tests import test_anydesk
        loader = unittest.TestLoader()
        suite = loader.loadTestsFromModule(test_anydesk)
        runner = unittest.TextTestRunner(verbosity=2)
        return runner.run(suite).wasSuccessful()
    
    elif suite_name == "ssh":
        from tests import test_ssh
        loader = unittest.TestLoader()
        suite = loader.loadTestsFromModule(test_ssh)
        runner = unittest.TextTestRunner(verbosity=2)
        return runner.run(suite).wasSuccessful()
    
    elif suite_name == "api":
        from tests import test_api
        loader = unittest.TestLoader()
        suite = loader.loadTestsFromModule(test_api)
        runner = unittest.TextTestRunner(verbosity=2)
        return runner.run(suite).wasSuccessful()
    
    else:
        print(f"Unknown test suite: {suite_name}")
        return False


if __name__ == '__main__':
    if len(sys.argv) > 1:
        # Run specific test suite
        success = run_specific_test_suite(sys.argv[1])
    else:
        # Run all tests
        success = run_all_tests()
    
    # Exit with appropriate code
    sys.exit(0 if success else 1)