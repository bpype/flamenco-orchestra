#!/bin/bash
# Sync rendered files from Flamenco Manager to local machine

set -e

# Check arguments
if [ -z "$1" ]; then
    echo "Usage: $0 <local_destination_path>"
    echo "Example: $0 ~/renders"
    exit 1
fi

LOCAL_PATH="$1"

# Get Flamenco Manager IP from terraform
cd "$(dirname "$0")"
MANAGER_IP=$(terraform output -raw flamenco_manager_public_ip 2>/dev/null) || {
    echo "Error: Could not get Flamenco Manager IP from terraform output"
    echo "Make sure you're in the gcp directory and terraform has been applied"
    exit 1
}

SSH_USER=$(grep -oP 'ssh_user\s*=\s*"\K[^"]+' terraform.tfvars 2>/dev/null) || SSH_USER="flamenco"

# Create local directory if it doesn't exist
mkdir -p "$LOCAL_PATH"

echo "Syncing renders from $MANAGER_IP to $LOCAL_PATH..."
rsync -avz --progress \
    "$SSH_USER@$MANAGER_IP:/mnt/nfs-share/render/" \
    "$LOCAL_PATH/"

echo "Sync complete!"
