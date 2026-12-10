#!/usr/bin/env bash
set -euo pipefail

# Test connection to BeagleBone Black
echo "Testing SSH connection to beaglebone.local..."

# Test SSH connection
echo "Testing SSH authentication..."
sshpass -p 1 ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password debian@beaglebone.local "hostname && whoami"
echo "✓ SSH: Connection successful"

# Write a test file
echo "Writing test file to BeagleBone..."
sshpass -p 1 ssh -o PubkeyAuthentication=no debian@beaglebone.local "echo 'Hello from template repo test on Thu Dec 10 2026' > /tmp/test.txt"
echo "✓ File written: /tmp/test.txt"

# Read the test file
echo "Reading test file from BeagleBone..."
sshpass -p 1 ssh -o PubkeyAuthentication=no debian@beaglebone.local "cat /tmp/test.txt"
echo "✓ File read successful"

# Cleanup
echo "Cleaning up test file..."
sshpass -p 1 ssh -o PubkeyAuthentication=no debian@beaglebone.local "rm /tmp/test.txt"
echo "✓ Cleanup complete"

echo "All tests passed!"