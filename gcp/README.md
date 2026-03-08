# Flamenco Orchestra — Google Cloud (CPU Workers)

OpenTofu configuration for deploying CPU-based Flamenco render workers on Google Cloud Platform using Spot VMs.

## Overview

This setup deploys:
- **Flamenco Manager** with a persistent disk for NFS storage
- **CPU Workers** using Spot (preemptible) VMs for cost-effective Cycles rendering
- **VPC Network** with firewall rules for secure internal communication


## Quickstart

### 1. Set Up a GCP Project

1. Create or select a project in the [Google Cloud Console](https://console.cloud.google.com/).
2. Enable the **Compute Engine API** for the project.

### 2. Authenticate

```bash
gcloud auth application-default login
```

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
# GCP project
gcp_project_id = "your-gcp-project-id"
gcp_region     = "us-central1"
gcp_zone       = "us-central1-a"

# Workload
worker_count        = 5
worker_machine_type = "e2-standard-8"   # or n2-highcpu-16 for production
use_spot            = true

# Storage
nfs_volume_size = 2048   # GB

# SSH
ssh_user            = "flamenco"
ssh_public_key_path = "~/.ssh/id_ed25519.pub"

# Security (recommended)
allowed_ssh_sources = ["YOUR_PUBLIC_IP/32"]
```

Find your public IP:

```bash
curl -s ifconfig.me
```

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
ssh -L 8080:localhost:8080 flamenco@<manager-ip>
# Open http://localhost:8080
```

## Configuration Reference

| Variable | Description | Default |
|----------|-------------|---------|
| `gcp_project_id` | GCP project ID | (required) |
| `gcp_region` | Compute region | `us-central1` |
| `gcp_zone` | Compute zone | `us-central1-a` |
| `worker_count` | Number of CPU workers | `5` |
| `worker_machine_type` | Worker machine type | `e2-standard-8` |
| `use_spot` | Use Spot (preemptible) VMs | `true` |
| `nfs_volume_size` | Storage disk size in GB | `2048` |
| `nfs_server_machine_type` | Manager machine type | `e2-standard-2` |
| `ssh_user` | SSH username | `flamenco` |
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
ssh flamenco@<ip>

# Check status
cloud-init status

# Wait for completion
cloud-init status --wait

# View full log
tail -f /var/log/cloud-init-output.log

# Worker-specific log
cat /var/log/cloud-init-worker.log
```

## Troubleshooting

### NFS Mount Fails

```bash
# On Manager — check exports
showmount -e localhost

# On worker — test connectivity
nc -zv <manager-private-ip> 2049
```

### Worker Not Connecting

```bash
systemctl status flamenco-worker
journalctl -u flamenco-worker -f
systemctl restart flamenco-worker
```

### Spot VM Preempted

GCP Spot VMs can be terminated with 30 seconds notice. When this happens, the instance shows as `TERMINATED` in OpenTofu state. Recreate it:

```bash
tofu apply
```

## Cleanup

```bash
tofu destroy
```

> **Warning**: This deletes all VMs and storage, including rendered frames. Back up your renders first.

## Cost Notes

Spot VMs offer significant savings (60–90% vs. on-demand) but can be preempted. For uninterrupted rendering, set `use_spot = false`.

Recommended machine types by workload:

| Use Case | Machine Type |
|----------|-------------|
| Testing / trials | `e2-standard-8` |
| Production CPU rendering | `n2-highcpu-16` or `c3-highcpu-22` |

## Resources

- [Flamenco Documentation](https://flamenco.blender.org/usage/)
- [OpenTofu Documentation](https://opentofu.org/docs/)
- [GCP Spot VMs](https://cloud.google.com/compute/docs/instances/spot)
- [GCP Machine Types](https://cloud.google.com/compute/docs/machine-resource)
- [Google Cloud Provider](https://registry.terraform.io/providers/hashicorp/google/latest/docs)
