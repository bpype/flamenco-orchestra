#!/bin/bash
# CPU Worker Setup Script for GCP
# This script runs on first boot to configure the CPU worker for Cycles CPU rendering

set -e
exec > >(tee -a /var/log/cloud-init-worker.log) 2>&1

echo "=========================================="
echo "CPU Worker Setup - $(date)"
echo "=========================================="

# Update and install packages
echo "Installing packages..."
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y \
    nfs-common \
    software-properties-common \
    wget \
    gnupg \
    libxrender1 \
    libxi6 \
    libxkbcommon0 \
    libsm6 \
    libgl1 \
    libegl1 \
    libxxf86vm1 \
    libxfixes3 \
    libdbus-1-3

# Install Google Cloud Ops Agent for better metrics and logging
echo "Installing Google Cloud Ops Agent..."
curl -sSO https://dl.google.com/cloudagents/add-google-cloud-ops-agent-repo.sh
bash add-google-cloud-ops-agent-repo.sh --also-install
rm add-google-cloud-ops-agent-repo.sh

# ============================================
# NFS Client Setup
# ============================================
NFS_SERVER_IP="${nfs_server_ip}"

# Create mount point
mkdir -p /mnt/nfs-share

# Add to fstab for auto-mount on boot
if ! grep -q "$NFS_SERVER_IP:/mnt/nfs-share" /etc/fstab; then
    echo "$NFS_SERVER_IP:/mnt/nfs-share /mnt/nfs-share nfs defaults,_netdev,nofail 0 0" >> /etc/fstab
    echo "Added NFS mount to fstab"
fi

# Wait for NFS server to be ready (timeout after 5 minutes)
echo "Waiting for NFS server $NFS_SERVER_IP to be ready..."
timeout 300 bash -c "until showmount -e $NFS_SERVER_IP 2>/dev/null; do
    echo 'NFS server not ready yet, retrying...'
    sleep 5
done" || {
    echo "ERROR: NFS server not ready within timeout"
    exit 1
}
echo "NFS server is ready"

# Mount the NFS share
echo "Mounting NFS share..."
mount -a || {
    echo "ERROR: Failed to mount NFS share"
    exit 1
}

# Verify mount
if mountpoint -q /mnt/nfs-share; then
    echo "NFS mount successful"
    df -h /mnt/nfs-share
else
    echo "ERROR: NFS mount verification failed"
    exit 1
fi

# Create test file to verify write access
HOSTNAME=$(hostname)
if touch /mnt/nfs-share/.test-$HOSTNAME; then
    echo "NFS write test successful: created .test-$HOSTNAME"
else
    echo "WARNING: NFS write test failed"
fi

# If a symlink for caches does not exist, create it
# XXX Make project depnendent
if [ ! -L /studio/projects/singularity/caches ]; then
    echo "Creating symlink for Blender cache directory..."
    rm -rf /studio/projects/singularity/caches
    mkdir -p /studio/projects/singularity
    ln -s /mnt/nfs-share/caches /studio/projects/singularity/caches
fi


echo "NFS client setup complete"

# ============================================
# Flamenco Worker Setup
# ============================================
echo "Creating Flamenco Worker systemd service..."
cat > /etc/systemd/system/flamenco-worker.service << SERVICE
[Unit]
Description=Flamenco Worker
After=network.target remote-fs.target
Requires=remote-fs.target

[Service]
Type=simple
WorkingDirectory=/mnt/nfs-share/software/flamenco
ExecStart=/mnt/nfs-share/software/flamenco/flamenco-worker -manager http://$NFS_SERVER_IP:8080
Restart=on-failure
RestartSec=5
# Allow graceful shutdown (spot instances get ~30s notice)
TimeoutStopSec=25

[Install]
WantedBy=multi-user.target
SERVICE

echo "Starting Flamenco Worker..."
systemctl daemon-reload
systemctl enable flamenco-worker
systemctl start flamenco-worker
sleep 2
if systemctl is-active --quiet flamenco-worker; then
    echo "Flamenco Worker is running"
else
    echo "WARNING: Flamenco Worker failed to start"
fi

# ============================================
# Final CPU Worker Setup Summary
# ============================================
echo "=========================================="
echo "CPU Worker Setup Summary"
echo "=========================================="
echo "Date: $(date)"
echo "Hostname: $(hostname)"
echo ""
echo "Blender version:"
blender --version 2>/dev/null | head -2 || echo "Blender not found"
echo ""
echo "NFS mount status:"
df -h /mnt/nfs-share 2>/dev/null || echo "NFS not mounted"
echo ""
echo "Flamenco Worker status:"
systemctl status flamenco-worker --no-pager || echo "Flamenco Worker not running"
echo "=========================================="
echo "CPU worker setup complete!"
echo "=========================================="
