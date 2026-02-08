# Flamenco Orchestra - DigitalOcean GPU Render Farm

OpenTofu configuration for deploying GPU-accelerated Blender rendering infrastructure on DigitalOcean using Flamenco.

## Overview

This setup deploys:
- **Flamenco Manager** with shared NFS storage for render data
- **GPU Workers** with NVIDIA L40S or RTX 6000 for OptiX/CUDA rendering
- **VPC Network** for secure internal communication
- **Firewall Rules** for access control

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                         VPC Network                         │
│                                                             │
│   ┌──────────────────────────────────────────────────────┐  │
│   │               Flamenco Manager                       │  │
│   │                                                      │  │
│   │   ┌────────────┐  ┌─────────────────────────────┐    │  │
│   │   │ Storage    │  │ Flamenco Manager (:8080)    │    │  │
│   │   │ /mnt/nfs   │  │ - Blender 5.0               │    │  │
│   │   │            │  │ - Flamenco binaries         │    │  │
│   │   └────────────┘  └─────────────────────────────┘    │  │
│   └──────────────────────────────────────────────────────┘  │
│                              │                              │
│                    NFS + Flamenco API                       │
│            ┌─────────────────┼─────────────────┐            │
│            ▼                 ▼                 ▼            │
│   ┌────────────────┐ ┌────────────────┐ ┌────────────────┐  │
│   │ GPU Worker 1   │ │ GPU Worker 2   │ │ GPU Worker N   │  │
│   │ NVIDIA L40S    │ │ NVIDIA L40S    │ │ NVIDIA L40S    │  │
│   │ /mnt/nfs-share │ │ /mnt/nfs-share │ │ /mnt/nfs-share │  │
│   └────────────────┘ └────────────────┘ └────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

## Quickstart

### 1. Create a DigitalOcean Account

1. Sign up at [digitalocean.com](https://www.digitalocean.com/)
2. Add a payment method to your account
3. Request GPU Droplet access if needed (GPU droplets may require approval)

### 2. Generate API Credentials

You need two types of credentials:

#### DigitalOcean API Token (for Tofu to manage resources)

1. Go to [API Tokens](https://cloud.digitalocean.com/account/api/tokens)
2. Click **Generate New Token**
3. Name it (e.g., `flamenco-tofu`)
4. Select **Full Access** (read + write)
5. Copy the token (you won't see it again)

#### Spaces Access Keys (for Terraform state storage)

1. Go to [API > Spaces Keys](https://cloud.digitalocean.com/account/api/spaces)
2. Click **Generate New Key**
3. Name it (e.g., `flamenco-tfstate`)
4. Copy both the **Access Key** and **Secret Key**

### 3. Create Spaces Bucket for State Storage

Create a bucket to store the Terraform state file:

1. Go to [Spaces Object Storage](https://cloud.digitalocean.com/spaces)
2. Click **Create** > **Spaces Object Storage**
3. Choose region: `Amsterdam 3` (ams3)
4. Name: `flamenco-orchestra-tfstate`
5. Click **Create a Space**

### 4. Set Up Local Environment

#### Install OpenTofu

```bash
# macOS
brew install opentofu

# Verify installation
tofu version
```

#### Generate SSH Key (if you don't have one)

```bash
ssh-keygen -t ed25519 -C "your_email@example.com"
```

#### Create Environment File

Create a `.env.local` file for Spaces credentials (used for state storage):

```bash
cat > .env.local << 'EOF'
export AWS_ACCESS_KEY_ID="your-spaces-access-key"
export AWS_SECRET_ACCESS_KEY="your-spaces-secret-key"
EOF
```

Source it when working in this directory:

```bash
source .env.local
```

### 5. Configure Terraform Variables

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
# DigitalOcean API token
do_token = "dop_v1_YOUR_TOKEN_HERE"

# Region (must match Spaces region or be nearby for latency)
region = "ams3"

# Number of GPU workers
gpu_worker_count = 5

# GPU type: "gd-gpu-l40s-1" (L40S) or "gd-gpu-rtx6000-1" (RTX 6000)
gpu_worker_size = "gd-gpu-l40s-1"

# NFS storage size in GB
nfs_volume_size = 2048

# Path to your SSH public key
ssh_public_key_path = "~/.ssh/id_ed25519.pub"

# Restrict access to your IP (recommended)
allowed_ssh_sources = ["YOUR_PUBLIC_IP/32"]
allowed_web_sources = ["YOUR_PUBLIC_IP/32"]
```

Find your public IP:

```bash
curl -s ifconfig.me
```

### 6. Deploy

```bash
# Load Spaces credentials
source .env.local

# Initialize (downloads providers, sets up state backend)
tofu init

# Preview changes
tofu plan

# Deploy infrastructure
tofu apply
```

### 7. Access Your Render Farm

```bash
# Get all connection info
tofu output

# SSH into Flamenco Manager
$(tofu output -raw ssh_connection_flamenco_manager)

# Open Flamenco Manager in browser
open $(tofu output -raw flamenco_manager_url)
```

## Security Notice

By default, this setup can expose ports to the internet. For production use:

1. **Restrict firewall rules** in `terraform.tfvars`:
   ```hcl
   allowed_ssh_sources = ["YOUR_IP/32"]
   allowed_web_sources = ["YOUR_IP/32"]
   ```

2. **Use SSH tunneling** instead of exposing port 8080:
   ```bash
   ssh -L 8080:localhost:8080 root@<manager-ip>
   # Then open http://localhost:8080
   ```

## Configuration Reference

| Variable | Description | Default |
|----------|-------------|---------|
| `do_token` | DigitalOcean API token | (required) |
| `region` | Datacenter region | `nyc3` |
| `gpu_worker_count` | Number of GPU workers | `5` |
| `gpu_worker_size` | GPU droplet size | `gd-gpu-l40s-1` |
| `nfs_volume_size` | Storage size in GB | `2048` |
| `nfs_server_size` | Manager droplet size | `s-4vcpu-8gb` |
| `ssh_public_key_path` | Path to SSH public key | `~/.ssh/id_rsa.pub` |
| `allowed_ssh_sources` | CIDRs for SSH access | `["0.0.0.0/0"]` |
| `allowed_web_sources` | CIDRs for web access | `[]` |

## Using the Render Farm

### Verify Workers Connected

1. Open Flamenco Manager URL in browser
2. Go to **Workers** tab
3. All workers should show as "Available"

### Submit Render Job

1. Open Blender on your local machine
2. Install [Flamenco add-on](https://flamenco.blender.org/usage/quickstart/)
3. Configure Manager URL in add-on settings
4. Submit job via Flamenco panel

### Monitor GPU Usage

```bash
# SSH into a worker
ssh root@<worker-ip>

# Watch GPU utilization
watch -n 1 nvidia-smi
```

### Sync Rendered Frames

```bash
./sync-renders.sh ~/renders
```

### Update Blender Version

```bash
./update-blender.sh https://download.blender.org/release/Blender5.0/blender-5.0.0-linux-x64.tar.xz
```

## Monitoring Cloud-Init

After deployment, VMs run setup scripts. Check progress:

```bash
# SSH into VM
ssh root@<ip>

# Check status
cloud-init status

# Wait for completion
cloud-init status --wait

# View logs
tail -f /var/log/cloud-init-output.log
```

## Troubleshooting

### State Backend Errors

If `tofu init` fails with S3 errors:

```bash
# Verify credentials are set
echo $AWS_ACCESS_KEY_ID

# Re-source environment
source .env.local

# Retry init
tofu init
```

### NFS Mount Fails

```bash
# On Manager - check exports
showmount -e localhost

# On worker - test connectivity
nc -zv <manager-private-ip> 2049
```

### Worker Not Connecting

```bash
# Check service status
systemctl status flamenco-worker

# View logs
journalctl -u flamenco-worker -f

# Restart service
systemctl restart flamenco-worker
```

### GPU Not Detected

```bash
# Check NVIDIA driver
nvidia-smi

# Check cloud-init GPU setup log
cat /var/log/cloud-init-gpu.log
```

## Cleanup

```bash
tofu destroy
```

**Warning**: This deletes all VMs, storage, and rendered data. Back up first.

## Cost Estimation

DigitalOcean GPU droplets are billed hourly. Example costs (as of 2024):

| Resource | Hourly | Monthly |
|----------|--------|---------|
| GPU Droplet (L40S) | ~$2.23 | ~$1,600 |
| GPU Droplet (RTX 6000) | ~$1.34 | ~$960 |
| Manager (s-4vcpu-8gb) | ~$0.06 | ~$48 |
| Volume Storage (per GB) | - | ~$0.10 |

**Tip**: Destroy workers when not rendering to minimize costs.

## Resources

- [Flamenco Documentation](https://flamenco.blender.org/usage/)
- [OpenTofu Documentation](https://opentofu.org/docs/)
- [DigitalOcean GPU Droplets](https://docs.digitalocean.com/products/droplets/how-to/create-gpu-droplets/)
- [DigitalOcean Spaces](https://docs.digitalocean.com/products/spaces/)
- [DigitalOcean Terraform Provider](https://registry.terraform.io/providers/digitalocean/digitalocean/latest/docs)
