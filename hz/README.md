# Flamenco Orchestra — Hetzner Cloud (CPU Workers)

OpenTofu configuration for deploying CPU-based Flamenco render workers on Hetzner Cloud.

## Overview

This setup deploys:
- **Flamenco Manager** with an attached Hetzner volume for NFS storage
- **CPU Workers** (ARM64 or x86) for Cycles CPU rendering
- **Private Network** for secure internal communication
- **Firewall Rules** for access control

## Quickstart

### 1. Create a Hetzner Cloud Account

Sign up at [hetzner.com/cloud](https://www.hetzner.com/cloud) and add a payment method.

### 2. Generate an API Token

Hetzner API tokens are **project-scoped** — the token determines which project the resources are created in.

1. Open the [Hetzner Cloud Console](https://console.hetzner.cloud) and navigate to the target project.
2. Go to **Security** > **API Tokens**.
3. Click **Generate API Token**, give it a name, and select **Read & Write**.
4. Copy the token (you won't see it again).

### 3. Install OpenTofu

```bash
brew install opentofu   # macOS
tofu version
```

### 4. Generate SSH Key (if needed)

```bash
ssh-keygen -t ed25519 -C "your_email@example.com"
```

### 5. Configure Variables

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
# Hetzner API token (determines the target project)
hcloud_token = "YOUR_HETZNER_API_TOKEN"

# Datacenter location
location = "nbg1"   # nbg1 (Nuremberg), fsn1 (Falkenstein), hel1 (Helsinki)

# Workers
worker_count       = 5
worker_server_type = "cpx21"   # See server types below

# Storage (Hetzner volume, GB)
nfs_volume_size = 100

# SSH
ssh_public_key_path = "~/.ssh/id_ed25519.pub"

# Security (recommended)
allowed_ssh_sources = ["YOUR_PUBLIC_IP/32"]
```

Find your public IP:

```bash
curl -s ifconfig.me
```

**Common server types:**

| Type | vCPUs | RAM | Architecture | Notes |
|------|-------|-----|--------------|-------|
| `cpx21` | 3 | 4 GB | AMD x86 | Entry-level |
| `cpx31` | 4 | 8 GB | AMD x86 | Good for rendering |
| `cpx51` | 16 | 32 GB | AMD x86 | High-core CPU |
| `cax21` | 4 | 8 GB | ARM64 | Cost-efficient |
| `cax41` | 16 | 32 GB | ARM64 | High-core ARM |

### 6. Deploy

```bash
tofu init
tofu plan
tofu apply
```

### 7. Access Your Render Farm

```bash
# All outputs
tofu output

# SSH into Flamenco Manager
$(tofu output -raw ssh_connection_flamenco_manager)

# Open Flamenco Manager in browser
open $(tofu output -raw flamenco_manager_url)
```

## Security Notice

By default SSH access may be open broadly. For production use, restrict it in `terraform.tfvars`:

```hcl
allowed_ssh_sources = ["YOUR_IP/32"]
```

Or access Flamenco Manager via SSH tunnel without exposing port 8080:

```bash
ssh -L 8080:localhost:8080 root@<manager-ip>
# Open http://localhost:8080
```

## Configuration Reference

| Variable | Description | Default |
|----------|-------------|---------|
| `hcloud_token` | Hetzner Cloud API token | (required) |
| `location` | Datacenter location | `nbg1` |
| `project_name` | Resource name prefix | `flamenco-orchestra` |
| `worker_count` | Number of CPU workers | `5` |
| `worker_server_type` | Worker server type | `cpx21` |
| `manager_server_type` | Manager server type | `cx21` |
| `nfs_volume_size` | Volume size in GB | `100` |
| `ssh_public_key_path` | Path to SSH public key | `~/.ssh/id_rsa.pub` |
| `allowed_ssh_sources` | CIDRs allowed for SSH | `["0.0.0.0/0"]` |

## Using the Render Farm

### Verify Workers Connected

1. Open the Flamenco Manager URL in your browser.
2. Go to the **Workers** tab — all workers should show as **Available**.

### Submit a Render Job

1. Install the [Flamenco add-on](https://flamenco.blender.org/usage/quickstart/) in Blender.
2. Set the Manager URL in add-on settings.
3. Submit the job via the Flamenco panel.

### Sync Rendered Frames

```bash
python manage.py sync-renders ~/renders
```

### Update Blender Version

```bash
python manage.py update-blender https://download.blender.org/release/Blender5.0/blender-5.0.0-linux-x64.tar.xz
```

## Monitoring Cloud-Init

After deployment, VMs run setup scripts via cloud-init. Check progress:

```bash
# SSH into a VM
ssh root@<ip>

# Check status
cloud-init status

# Wait for completion
cloud-init status --wait

# View full log
tail -f /var/log/cloud-init-output.log

# NFS-specific log
cat /var/log/cloud-init-manager.log
```

## Troubleshooting

### NFS Mount Fails

```bash
# On Manager — check exports
showmount -e localhost

# On worker — test connectivity
nc -zv <manager-private-ip> 2049

# On worker — manual mount
mount -t nfs <manager-private-ip>:/mnt/nfs-share /mnt/nfs-share
```

### Worker Not Connecting

```bash
systemctl status flamenco-worker
journalctl -u flamenco-worker -f
systemctl restart flamenco-worker
```

## Cleanup

```bash
tofu destroy
```

> **Warning**: This deletes all servers and the storage volume, including rendered frames. Back up your renders first.

## Cost Notes

Hetzner is one of the most cost-effective providers for CPU rendering. Pricing is hourly.

Example costs (approximate, as of 2025):

| Resource | Hourly | Monthly |
|----------|--------|---------|
| `cpx21` worker | ~€0.007 | ~€4.90 |
| `cpx51` worker | ~€0.039 | ~€27.90 |
| `cax41` worker (ARM) | ~€0.033 | ~€23.90 |
| Volume storage (per GB) | — | ~€0.052 |

**Tip**: Destroy workers when not rendering to avoid unnecessary charges.

## Resources

- [Flamenco Documentation](https://flamenco.blender.org/usage/)
- [OpenTofu Documentation](https://opentofu.org/docs/)
- [Hetzner Cloud Console](https://console.hetzner.cloud)
- [Hetzner Server Types](https://www.hetzner.com/cloud#pricing)
- [Hetzner Provider](https://registry.terraform.io/providers/hetznercloud/hcloud/latest/docs)
