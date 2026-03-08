#!/bin/bash
# NFS Server Setup Script for GCP
# This script runs on first boot to configure the NFS server

set -e
exec > >(tee -a /var/log/cloud-init-manager.log) 2>&1

echo "=========================================="
echo "NFS Server Setup - $(date)"
echo "=========================================="

# Update and install packages
echo "Installing packages..."
apt-get update

# Install Google Cloud Ops Agent for better metrics and logging
echo "Installing Google Cloud Ops Agent..."
curl -sSO https://dl.google.com/cloudagents/add-google-cloud-ops-agent-repo.sh
bash add-google-cloud-ops-agent-repo.sh --also-install
rm add-google-cloud-ops-agent-repo.sh

DEBIAN_FRONTEND=noninteractive apt-get install -y \
    nfs-kernel-server \
    nfs-common \
    libxrender1 \
    libxi6 \
    libxkbcommon0 \
    libsm6 \
    libgl1 \
    libegl1 \
    libxxf86vm1 \
    libxfixes3 \
    libdbus-1-3

# Configure fixed ports for NFS RPC services (required for firewall)
echo "Configuring NFS fixed ports..."
mkdir -p /etc/nfs.conf.d
cat > /etc/nfs.conf.d/fixed-ports.conf << 'NFSCONF'
[mountd]
port = 20048

[statd]
port = 20049

[lockd]
port = 32803
udp-port = 32769
NFSCONF

# Wait for volume to be attached
echo "Waiting for volume attachment..."
VOLUME_DEVICE="${volume_device}"
timeout 120 bash -c "until [ -e $VOLUME_DEVICE ]; do sleep 2; done" || {
    echo "ERROR: Volume not attached within timeout"
    exit 1
}
echo "Volume detected: $VOLUME_DEVICE"

# Create mount point
mkdir -p /mnt/nfs-share

# Check if filesystem exists, format if needed
if ! blkid $VOLUME_DEVICE; then
    echo "Formatting volume with ext4..."
    mkfs.ext4 $VOLUME_DEVICE
else
    echo "Volume already has filesystem"
fi

# Mount the volume
echo "Mounting volume to /mnt/nfs-share..."
mount $VOLUME_DEVICE /mnt/nfs-share

# Add to fstab for persistence
if ! grep -q "$VOLUME_DEVICE" /etc/fstab; then
    echo "$VOLUME_DEVICE /mnt/nfs-share ext4 defaults,nofail,discard 0 2" >> /etc/fstab
    echo "Added fstab entry"
fi

# Set permissions
chmod 777 /mnt/nfs-share

# Create necessary directories
mkdir -p /mnt/nfs-share/shared
mkdir -p /mnt/nfs-share/render
mkdir -p /mnt/nfs-share/caches

# Configure NFS exports
# Note: 'insecure' allows connections from non-privileged ports (>1024),
# which is required in GCP where the networking layer may not preserve source ports
echo "Configuring NFS exports..."
cat > /etc/exports << 'EXPORTS'
/mnt/nfs-share *(rw,sync,no_subtree_check,no_root_squash,insecure)
EXPORTS

# Download and install Flamenco (skip if already present)
if [ -x /mnt/nfs-share/software/flamenco/flamenco-manager ]; then
    echo "Flamenco already installed, skipping download"
else
    echo "Installing Flamenco..."
    mkdir -p /mnt/nfs-share/software/flamenco
    wget -q https://flamenco.blender.org/downloads/flamenco-3.8.2-linux-amd64.tar.gz -O /tmp/flamenco.tar.gz
    tar -xzf /tmp/flamenco.tar.gz -C /mnt/nfs-share/software/flamenco --strip-components=1
    rm /tmp/flamenco.tar.gz
    chmod -R 755 /mnt/nfs-share/software/flamenco
    echo "Flamenco installed to /mnt/nfs-share/software/flamenco"
fi
ls -la /mnt/nfs-share/software/flamenco

# Download Flamenco third-party job scripts (skip if already present)
mkdir -p /mnt/nfs-share/software/flamenco/scripts
if [ -f /mnt/nfs-share/software/flamenco/scripts/cycles_optix_gpu.js ]; then
    echo "Flamenco scripts already present, skipping download"
else
    echo "Downloading Flamenco scripts..."
    wget -L -q https://flamenco.blender.org/third-party-jobs/cycles-optix-gpu/cycles_optix_gpu.js \
        -O /mnt/nfs-share/software/flamenco/scripts/cycles_optix_gpu.js || {
        echo "WARNING: Failed to download cycles_optix_gpu.js"
    }
fi
ls -la /mnt/nfs-share/software/flamenco/scripts/

# Create Flamenco Manager configuration (skip if already present)
if [ -f /mnt/nfs-share/software/flamenco/flamenco-manager.yaml ]; then
    echo "Flamenco Manager configuration already exists, skipping"
else
    echo "Creating Flamenco Manager configuration..."
    cat > /mnt/nfs-share/software/flamenco/flamenco-manager.yaml << 'FLAMENCO'
_meta:
  version: 3
manager_name: Flamenco
database: flamenco-manager.sqlite
database_check_period: 10m0s
listen: :8080
autodiscoverable: true
local_manager_storage_path: ./flamenco-manager-storage
shared_storage_path: /mnt/nfs-share/shared
shaman:
  enabled: true
  garbageCollect:
    period: 24h0m0s
    maxAge: 744h0m0s
task_timeout: 10m0s
worker_timeout: 1m0s
blocklist_threshold: 3
task_fail_after_softfail_count: 3
mqtt:
  client:
    enabled: false
    broker: ""
    clientID: flamenco
    topic_prefix: flamenco
    username: ""
    password: ""
variables:
  blender:
    values:
    - platform: linux
      value: /mnt/nfs-share/software/blender/blender
    - platform: windows
      value: /mnt/nfs-share/software/blender/blender
    - platform: darwin
      value: /mnt/nfs-share/software/blender/blender
  blenderArgs:
    values:
    - platform: all
      value: -b -y
FLAMENCO
    chmod 644 /mnt/nfs-share/software/flamenco/flamenco-manager.yaml
fi

# Download and install Blender (skip if already present)
if [ -x /mnt/nfs-share/software/blender/blender ]; then
    echo "Blender already installed, skipping download"
else
    echo "Installing Blender 5.0.0..."
    mkdir -p /mnt/nfs-share/software/blender
    wget -q "https://download.blender.org/release/Blender5.0/blender-5.0.0-linux-x64.tar.xz" -O /tmp/blender.tar.xz
    tar -xJf /tmp/blender.tar.xz -C /mnt/nfs-share/software/blender --strip-components=1
    rm /tmp/blender.tar.xz
    chmod -R 755 /mnt/nfs-share/software/blender
    echo "Blender installed to /mnt/nfs-share/software/blender"
fi
/mnt/nfs-share/software/blender/blender --version

# Create Flamenco Manager systemd service
echo "Creating Flamenco Manager systemd service..."
cat > /etc/systemd/system/flamenco-manager.service << 'SERVICE'
[Unit]
Description=Flamenco Manager
After=network.target nfs-kernel-server.service
Requires=nfs-kernel-server.service

[Service]
Type=simple
WorkingDirectory=/mnt/nfs-share/software/flamenco
ExecStart=/mnt/nfs-share/software/flamenco/flamenco-manager
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
SERVICE

# Restart rpcbind and export NFS shares
systemctl restart rpcbind
echo "Exporting NFS shares..."
exportfs -ra

# Start NFS server
systemctl enable nfs-kernel-server
systemctl restart nfs-kernel-server

# Verify NFS port configuration
echo "Verifying NFS port configuration..."
rpcinfo -p localhost

# Verify NFS server status
if systemctl is-active --quiet nfs-kernel-server; then
    echo "NFS server is running successfully"
else
    echo "ERROR: NFS server failed to start"
    exit 1
fi

# Enable and start Flamenco Manager
echo "Starting Flamenco Manager..."
systemctl daemon-reload
systemctl enable flamenco-manager
systemctl start flamenco-manager
sleep 2
if systemctl is-active --quiet flamenco-manager; then
    echo "Flamenco Manager is running"
else
    echo "WARNING: Flamenco Manager failed to start"
fi

echo "=========================================="
echo "NFS server setup complete at $(date)"
echo "=========================================="
