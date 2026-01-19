#!/bin/bash
# Update Blender on the Flamenco Manager without rebuilding the VM
#
# Usage: ./update-blender.sh <blender_download_url>
# Example: ./update-blender.sh https://download.blender.org/release/Blender4.3/blender-4.3.2-linux-x64.tar.xz

set -e

if [ -z "$1" ]; then
    echo "Usage: $0 <blender_download_url>"
    echo "Example: $0 https://download.blender.org/release/Blender4.3/blender-4.3.2-linux-x64.tar.xz"
    exit 1
fi

BLENDER_URL="$1"

cd "$(dirname "$0")"
MANAGER_IP=$(terraform output -raw flamenco_manager_public_ip 2>/dev/null) || {
    echo "Error: Could not get Flamenco Manager IP from terraform output"
    exit 1
}

SSH_USER=$(grep -oP 'ssh_user\s*=\s*"\K[^"]+' terraform.tfvars 2>/dev/null) || SSH_USER="flamenco"

echo "Updating Blender on Flamenco Manager ($MANAGER_IP)..."
echo "URL: $BLENDER_URL"

ssh -o StrictHostKeyChecking=accept-new "$SSH_USER@$MANAGER_IP" bash -s << EOF
set -e
echo "Downloading Blender..."
wget -q "$BLENDER_URL" -O /tmp/blender.tar.xz
echo "Installing..."
sudo rm -rf /mnt/nfs-share/software/blender
sudo mkdir -p /mnt/nfs-share/software/blender
sudo tar -xJf /tmp/blender.tar.xz -C /mnt/nfs-share/software/blender --strip-components=1
rm /tmp/blender.tar.xz
sudo chmod -R 755 /mnt/nfs-share/software/blender
/mnt/nfs-share/software/blender/blender --version
EOF

echo "Done!"
