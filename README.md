# Flamenco Orchestra - Multi-Cloud GPU/CPU Render Farm

Terraform configurations for deploying scalable Blender render infrastructure with Flamenco.

## Security Notice

**Important**: By default, this setup exposes the Flamenco Manager (port 8080) and SSH (port 22) to the public internet. Before deploying to production:

1. **Use a VPN**: Deploy the infrastructure within a VPN and access Flamenco Manager through the VPN tunnel, or
2. **Restrict firewall rules**: Edit `allowed_ssh_sources` in your `terraform.tfvars` to limit access to your IP address only:
   ```hcl
   allowed_ssh_sources = ["YOUR_PUBLIC_IP/32"]
   ```
3. **Use SSH tunneling**: Access Flamenco Manager through an SSH tunnel instead of exposing port 8080:
   ```bash
   ssh -L 8080:localhost:8080 user@<flamenco-manager-ip>
   # Then open http://localhost:8080 in your browser
   ```

The Flamenco Manager contains your project files and render outputs. Exposing it to the public internet without proper security measures puts your data at risk.

---

## Overview

This repository contains **independent** Terraform configurations for two cloud providers:

| Directory | Provider | Worker Type | Use Case |
|-----------|----------|-------------|----------|
| `do/` | DigitalOcean | GPU (RTX 6000) | OptiX/CUDA rendering |
| `gcp/` | Google Cloud | CPU (Spot) | Cycles CPU rendering |
| `hz/` | Hetzner Cloud | CPU (ARM64/x86) | Cycles CPU rendering |

Both setups create:
- **Flamenco Manager** with shared NFS storage for render data
- **Flamenco Workers** that connect to the Manager
- **Automated setup** via cloud-init/startup scripts

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                         VPC Network                          │
│                                                              │
│   ┌──────────────────────────────────────────────────────┐  │
│   │               Flamenco Manager                        │  │
│   │                                                       │  │
│   │   ┌────────────┐  ┌─────────────────────────────┐   │  │
│   │   │ Storage    │  │ Flamenco Manager (:8080)    │   │  │
│   │   │ /mnt/nfs   │  │ - Blender 5.0               │   │  │
│   │   │            │  │ - Flamenco binaries         │   │  │
│   │   └────────────┘  └─────────────────────────────┘   │  │
│   └──────────────────────────────────────────────────────┘  │
│                              │                               │
│                    NFS + Flamenco API                       │
│            ┌─────────────────┼─────────────────┐            │
│            ▼                 ▼                 ▼            │
│   ┌────────────────┐ ┌────────────────┐ ┌────────────────┐ │
│   │ Flamenco       │ │ Flamenco       │ │ Flamenco       │ │
│   │ Worker 1       │ │ Worker 2       │ │ Worker N       │ │
│   │ /mnt/nfs-share │ │ /mnt/nfs-share │ │ /mnt/nfs-share │ │
│   └────────────────┘ └────────────────┘ └────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

## Prerequisites

1. **Terraform** (>= 1.5.0)
   ```bash
   brew install terraform  # macOS
   ```

2. **Cloud Account & Credentials**
   - **DigitalOcean**: API token from https://cloud.digitalocean.com/account/api/tokens
   - **GCP**: Project with Compute Engine API enabled + `gcloud auth application-default login`
   - **Hetzner Cloud**: Project and API token from https://console.hetzner.cloud

3. **SSH Key Pair**
   ```bash
   ssh-keygen -t rsa -b 4096 -C "your_email@example.com"
   ```

---

## DigitalOcean Setup (GPU Workers)

Deploy GPU workers with NVIDIA RTX 6000 for OptiX rendering.

### 1. Configure Variables

```bash
cd do
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:
```hcl
do_token            = "dop_v1_YOUR_TOKEN_HERE"
region              = "nyc3"
gpu_worker_count    = 5
gpu_worker_size     = "gd-gpu-rtx6000-1"
nfs_volume_size     = 2048
ssh_public_key_path = "~/.ssh/id_rsa.pub"
allowed_ssh_sources = ["YOUR_IP/32"]
```

### 2. Deploy

```bash
cd do
terraform init
terraform plan
terraform apply
```

### 3. Access

```bash
# Get connection info
terraform output

# SSH to Flamenco Manager
terraform output ssh_connection_flamenco_manager

# Access Flamenco Manager URL
terraform output flamenco_manager_url
```

---

## GCP Setup (CPU Workers)

Deploy CPU workers with Spot instances for Cycles CPU rendering.

### 1. Configure Variables

```bash
cd gcp
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:
```hcl
gcp_project_id      = "your-gcp-project-id"
gcp_region          = "us-central1"
gcp_zone            = "us-central1-a"
worker_count        = 5
worker_machine_type = "e2-standard-8"
use_spot            = true
nfs_volume_size     = 2048
ssh_user            = "flamenco"
ssh_public_key_path = "~/.ssh/id_rsa.pub"
```

### 2. Authenticate with GCP

```bash
gcloud auth application-default login
```

### 3. Deploy

```bash
cd gcp
terraform init
terraform plan
terraform apply
```

### 4. Access

```bash
# Get connection info
terraform output

# SSH to Flamenco Manager
terraform output ssh_connection_flamenco_manager

# Access Flamenco Manager URL
terraform output flamenco_manager_url
```

---

## Hetzner Setup (CPU Workers)

Deploy CPU workers for Cycles CPU rendering.

### 1. Configure Variables

```bash
cd hz
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:
```hcl
hcloud_token        = "YOUR_HETZNER_API_TOKEN"
location            = "nbg1"
worker_count        = 5
worker_server_type  = "cpx21"
nfs_volume_size     = 100
ssh_public_key_path = "~/.ssh/id_rsa.pub"
```

### 2. Select your Project

Unlike other providers, Hetzner determines the project via the API token. To ensure resources are created in the correct project:

1.  Navigate to the desired project in your [Hetzner Cloud Console](https://console.hetzner.cloud).
2.  Go to **Security** > **API tokens**.
3.  Generate a new token with "Read & Write" permissions.
4.  Use this token for the `hcloud_token` variable in your `terraform.tfvars` file.

### 3. Deploy

```bash
cd hz
terraform init
terraform plan
terraform apply
```

### 4. Access

```bash
# Get connection info
terraform output

# SSH to Flamenco Manager
terraform output ssh_connection_flamenco_manager

# Access Flamenco Manager URL
terraform output flamenco_manager_url
```

---

## Monitoring Cloud-Init Progress

After deployment, VMs run cloud-init scripts to configure software.

### Check Status

```bash
# SSH into any VM
ssh user@<ip>

# Check cloud-init status
cloud-init status
# Returns: running, done, or error

# Wait for completion
cloud-init status --wait
```

### View Logs

```bash
# Main cloud-init log
tail -f /var/log/cloud-init-output.log

# Custom logs (Flamenco Manager)
cat /var/log/cloud-init-nfs.log

# Custom logs (Flamenco Worker - DigitalOcean)
cat /var/log/cloud-init-gpu.log
cat /var/log/cloud-init-nfs.log

# Custom logs (Flamenco Worker - GCP)
cat /var/log/cloud-init-worker.log
```

## Monitoring GPU Usage

```bash
watch -n 1 nvidia-smi
```

---

## Using the Render Farm

### 1. Access Flamenco Manager

```bash
# Get the URL
terraform output flamenco_manager_url
```

### 2. Verify Workers Connected

In Flamenco Manager UI:
- Go to Workers tab
- All workers should show as "Available"

### 3. Submit Render Job

1. Open Blender on your local machine
2. Install Flamenco add-on
3. Configure Manager URL
4. Submit job via Flamenco panel

### 4. Monitor Renders

- View job progress in Flamenco Manager UI
- Rendered frames appear in `/mnt/nfs-share/render/`

### 5. Sync Renders to Local Machine

Use the included script to download rendered frames:

```bash
# DigitalOcean
cd do
./sync-renders.sh ~/renders

# GCP
cd gcp
./sync-renders.sh ~/renders

# Hetzner
cd hz
./sync-renders.sh ~/renders
```

The script uses rsync to efficiently sync only new/changed files.

### 6. Update Blender Version

Blender 5.0.0 is installed by default. To update to a different version on a running farm:

```bash
# DigitalOcean
cd do
./update-blender.sh https://download.blender.org/release/Blender4.3/blender-4.3.2-linux-x64.tar.xz

# GCP
cd gcp
./update-blender.sh https://download.blender.org/release/Blender4.3/blender-4.3.2-linux-x64.tar.xz

# Hetzner
cd hz
./update-blender.sh https://download.blender.org/release/Blender4.3/blender-4.3.2-linux-x64.tar.xz
```

The script SSHs into the Flamenco Manager and replaces the Blender installation. Workers automatically use the new version since Blender is on shared NFS storage.

---

## Cost Management

### DigitalOcean GPU Costs

| Resource | Approximate Cost |
|----------|------------------|
| Flamenco Manager (s-2vcpu-4gb) | $24/month |
| 2TB Block Storage | $200/month |
| 5x GPU RTX 6000 | ~$27,000/month |

**Save costs**: Destroy workers when idle:
```bash
cd do
terraform destroy -target=digitalocean_droplet.flamenco_workers
```

### GCP CPU Costs (Spot Pricing)

| Resource | Approximate Cost |
|----------|------------------|
| Flamenco Manager (e2-standard-2) | ~$50/month |
| 2TB SSD Disk | ~$340/month |
| 5x e2-standard-8 Spot Workers | ~$200/month (varies) |

**Save costs**: Use Spot VMs (default) which are 60-90% cheaper.

### Hetzner CPU Costs

| Resource | Approximate Cost |
|----------|------------------|
| Flamenco Manager (cx21) | ~$10/month |
| 100GB NVMe Volume | ~$5/month |
| 5x cpx21 Workers | ~$60/month |


## Troubleshooting

### NFS Mount Fails

```bash
# On Flamenco Manager - check exports
showmount -e localhost

# On worker - test connectivity
nc -zv <manager-private-ip> 2049

# On worker - manual mount
mount -t nfs <manager-private-ip>:/mnt/nfs-share /mnt/nfs-share
```

### Flamenco Worker Not Starting

```bash
# Check service status
systemctl status flamenco-worker

# View logs
journalctl -u flamenco-worker -f

# Restart service
systemctl restart flamenco-worker
```

### GCP Spot VM Preempted

Spot VMs can be terminated with 30s notice. When this happens:
- Terraform state shows instance as "TERMINATED"
- Run `terraform apply` to recreate

---

## Cleanup

### DigitalOcean

```bash
cd do
terraform destroy
```

### GCP

```bash
cd gcp
terraform destroy
```

### Hetzner

```bash
cd hz
terraform destroy
```

**Warning**: This deletes all data on storage. Create backups first.

---

## Resources

- [Flamenco Documentation](https://flamenco.blender.org/usage/)
- [DigitalOcean GPU Droplets](https://docs.digitalocean.com/products/droplets/how-to/create-gpu-droplets/)
- [GCP Spot VMs](https://cloud.google.com/compute/docs/instances/spot)
- [Terraform DigitalOcean Provider](https://registry.terraform.io/providers/digitalocean/digitalocean/latest/docs)
- [Terraform Google Provider](https://registry.terraform.io/providers/hashicorp/google/latest/docs)
- [Terraform Hetzner Provider](https://registry.terraform.io/providers/hetznercloud/hcloud/latest/docs)
