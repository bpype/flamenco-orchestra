# Flamenco Orchestra

OpenTofu configurations for deploying a scalable Blender render farm with [Flamenco](https://flamenco.blender.org/) across multiple cloud providers.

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

```bash
ssh-keygen -t ed25519 -C "your_email@example.com"
```

### Cloud Credentials

Each provider requires its own credentials — see the provider-specific README for details:

- **DigitalOcean** — API token + Spaces keys (state backend): [do/README.md](do/README.md)
- **GCP** — `gcloud auth application-default login`: [gcp/README.md](gcp/README.md)
- **Hetzner** — API token: [hz/README.md](hz/README.md)

## Security Notice

By default these configurations may expose Flamenco Manager (port 8080) and SSH (port 22) broadly. Before deploying to production:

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

## Using the Render Farm

Once deployed (see the provider README), the workflow is the same regardless of provider:

1. Grab the Manager URL: `tofu output flamenco_manager_url`
2. Open it in a browser and confirm all workers show as **Available**.
3. In Blender, install the [Flamenco add-on](https://flamenco.blender.org/usage/quickstart/), point it at the Manager URL, and submit a render job.
4. Rendered frames land in `/mnt/nfs-share/render/` on the Manager.
5. Sync frames locally with the included helper script:
   ```bash
   cd <provider>   # do / gcp / hz
   ./sync-renders.sh ~/renders
   ```

## Updating Blender

Blender lives on shared NFS storage, so updating it on the Manager propagates to all workers automatically:

```bash
cd <provider>
./update-blender.sh https://download.blender.org/release/Blender5.0/blender-5.0.0-linux-x64.tar.xz
```

## Cleanup

```bash
cd <provider>
tofu destroy
```

> **Warning**: This permanently deletes all VMs and storage volumes, including rendered frames. Back up your renders before destroying.

## Resources

- [Flamenco Documentation](https://flamenco.blender.org/usage/)
- [OpenTofu Documentation](https://opentofu.org/docs/)
