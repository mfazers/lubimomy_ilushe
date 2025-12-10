#!/bin/bash
# Deployment script for Remote Admin Toolkit
# This script provides a convenient way to run the deployment process
# Author: System Administrator
# Version: 1.0

echo "Remote Admin Toolkit - Deployment Script"
echo "========================================"

# Check if running on Windows with WSL or Cygwin
if [[ "$OSTYPE" == "cygwin" ]] || [[ "$OSTYPE" == "msys" ]]; then
    echo "Detected Windows environment"
    # Try to run PowerShell if available
    if command -v powershell.exe &> /dev/null; then
        echo "Running deployment using PowerShell..."
        powershell.exe -ExecutionPolicy Bypass -File "$(pwd)/deploy/main_deploy.ps1" "$@"
    else
        echo "Error: PowerShell not found. Please run main_deploy.ps1 directly in PowerShell as Administrator."
        exit 1
    fi
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    echo "Warning: This toolkit is designed for Windows systems."
    echo "Running on Linux is not supported for the main deployment."
    echo "You can only run the Python components (API server, tests)."
    
    case "$1" in
        "api")
            echo "Starting API server..."
            python3 "$(pwd)/server/api.py"
            ;;
        "test")
            echo "Running tests..."
            python3 "$(pwd)/run_tests.py" "${@:2}"
            ;;
        *)
            echo "Usage: $0 {api|test}"
            echo "  api  - Start the central API server"
            echo "  test - Run test suites"
            echo ""
            echo "For Windows deployment, please run main_deploy.ps1 in PowerShell as Administrator"
            ;;
    esac
else
    echo "This toolkit is designed for Windows systems."
    echo "Please run the deployment script in PowerShell on Windows."
    exit 1
fi