# Flamenco Orchestra

A set of automations for deploying a scalable render farm with [Flamenco](https://flamenco.blender.org/) across multiple cloud providers.

It uses [OpenTofu](https://opentofu.org/) for infrastructure deployment and management.

## Overview

This repository contains **independent** configurations for three cloud providers:

| Directory | Provider | Worker Type | Rendering |
|-----------|----------|-------------|-----------|
| [`do/`](do/README.md) | DigitalOcean | GPU (L40S / RTX 6000) | OptiX / CUDA |
| [`gcp/`](gcp/README.md) | Google Cloud | CPU (Spot VMs) | Cycles CPU |
| [`hz/`](hz/README.md) | Hetzner Cloud | CPU (ARM64 / x86) | Cycles CPU |

Each directory is self-contained — pick the provider that fits your workflow and follow its README.

## Architecture

All providers deploy the same logical setup:

```
┌─────────────────────────────────────────────────────────────┐
│                         VPC Network                         │
│                                                             │
│   ┌──────────────────────────────────────────────────────┐  │
│   │               Flamenco Manager                       │  │
│   │   ┌────────────┐  ┌─────────────────────────────┐    │  │
│   │   │  NFS/Block │  │  Flamenco Manager (:8080)   │    │  │
│   │   │  Storage   │  │  - Blender 5.0              │    │  │
│   │   └────────────┘  └─────────────────────────────┘    │  │
│   └──────────────────────────────────────────────────────┘  │
│                              │                              │
│                    NFS + Flamenco API                       │
│            ┌─────────────────┼─────────────────┐            │
│            ▼                 ▼                 ▼            │
│   ┌────────────────┐ ┌────────────────┐ ┌────────────────┐  │
│   │  Worker 1      │ │  Worker 2      │ │  Worker N      │  │
│   │  /mnt/nfs      │ │  /mnt/nfs      │ │  /mnt/nfs      │  │
│   └────────────────┘ └────────────────┘ └────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

- **Flamenco Manager** — coordinates jobs, hosts the web UI, serves shared storage over NFS.
- **Flamenco Workers** — pull tasks from the Manager and render frames.
- **Shared NFS Storage** — Blender installation and render output are accessible to all nodes.

## Prerequisites

### OpenTofu

```bash
brew install opentofu   # macOS
tofu version
```

### SSH Key

If you don't have an SSH key, you can generate one with:

```bash
ssh-keygen -t ed25519 -C "your_email@example.com"
```

### Cloud Credentials

Each provider requires its own credentials — see the provider-specific README for details:

- **DigitalOcean** — API token + Spaces keys (state backend): [do/README.md](do/README.md)
- **GCP** — `gcloud auth application-default login`: [gcp/README.md](gcp/README.md)
- **Hetzner** — API token: [hz/README.md](hz/README.md)

## Security Notice

By default these configurations may expose Flamenco Manager (port 8080) and SSH (port 22) broadly. Before deploying to production, consider one of these options:

1. **Restrict access** — set `allowed_ssh_sources` and `allowed_web_sources` in your `.tfvars` to your public IP:
   ```hcl
   allowed_ssh_sources = ["YOUR_PUBLIC_IP/32"]
   allowed_web_sources = ["YOUR_PUBLIC_IP/32"]
   ```
2. **Use SSH tunneling** — avoid exposing port 8080 by tunneling through SSH:
   ```bash
   ssh -L 8080:localhost:8080 root@<manager-ip>
   # Open http://localhost:8080
   ```

## Managing the Render Farm

Once deployed (see the provider README), several workflows are available via the `manage.py` script:

- Update Blender
- Sync rendered files from manager to local machine
- Sync local files to manager's NFS cache
- SSH into manager or workers
- List all droplets and their IPs
- Apply specific resources
- Destroy specific resources
- Recreate specific resources
- Status of the infrastructure

## Resources

- [Flamenco Documentation](https://flamenco.blender.org/usage/)
- [OpenTofu Documentation](https://opentofu.org/docs/)
