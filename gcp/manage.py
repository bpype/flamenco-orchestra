#!/usr/bin/env python3
"""Management script for Flamenco Orchestra GCP infrastructure."""

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def get_tfvar(name: str) -> str | None:
    """Read a string variable from terraform.tfvars."""
    tfvars_path = Path(__file__).parent / "terraform.tfvars"
    if not tfvars_path.exists():
        return None
    content = tfvars_path.read_text()
    match = re.search(rf'{re.escape(name)}\s*=\s*"([^"]+)"', content)
    return match.group(1) if match else None


def get_ssh_user() -> str:
    return get_tfvar("ssh_user") or "flamenco"


def get_gcloud_env() -> dict:
    """Get environment variables for gcloud commands."""
    env = os.environ.copy()
    project_id = get_tfvar("gcp_project_id")
    if project_id:
        env["CLOUDSDK_CORE_PROJECT"] = project_id
    return env


def run_cmd(cmd: list[str], capture: bool = False) -> subprocess.CompletedProcess | int:
    """Run a shell command."""
    print(f"Running: {' '.join(cmd)}")
    env = get_gcloud_env() if cmd[0] == "gcloud" else None
    if capture:
        return subprocess.run(cmd, capture_output=True, text=True, env=env)
    return subprocess.call(cmd, env=env)


def run_tofu(args: list[str], auto_approve: bool = False) -> int:
    """Run a tofu command."""
    cmd = ["tofu"] + args
    if auto_approve and args[0] in ("destroy", "apply"):
        cmd.append("-auto-approve")
    print(f"Running: {' '.join(cmd)}")
    return subprocess.call(cmd)


def get_tofu_output(key: str) -> str | None:
    """Get a value from tofu output."""
    result = subprocess.run(
        ["tofu", "output", "-json", key],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        return None
    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError:
        return None


# ---------------------------------------------------------------------------
# GCP-specific helpers
# ---------------------------------------------------------------------------

def get_terminated_workers() -> list[dict]:
    """Get list of terminated worker instances from GCP."""
    result = subprocess.run(
        [
            "gcloud", "compute", "instances", "list",
            "--filter=name~^worker- AND status=TERMINATED",
            "--format=json",
        ],
        capture_output=True,
        text=True,
        env=get_gcloud_env(),
    )

    if result.returncode != 0:
        print(f"Error listing instances: {result.stderr}")
        return []

    try:
        return json.loads(result.stdout) if result.stdout.strip() else []
    except json.JSONDecodeError:
        print(f"Error parsing gcloud output: {result.stdout}")
        return []


def get_worker_resource_index(instance_name: str) -> int | None:
    """Find the tofu resource index for a worker instance name."""
    result = subprocess.run(
        ["tofu", "state", "list"],
        capture_output=True, text=True
    )

    if result.returncode != 0:
        return None

    for line in result.stdout.strip().split("\n"):
        if line.startswith("google_compute_instance.flamenco_workers["):
            idx = int(line.split("[")[1].split("]")[0])
            show_result = subprocess.run(
                ["tofu", "state", "show", line],
                capture_output=True, text=True
            )
            if re.search(rf'name\s*=\s*"{re.escape(instance_name)}"', show_result.stdout):
                return idx

    return None


# ---------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------

def cmd_destroy(args: argparse.Namespace) -> int:
    """Handle destroy commands."""
    targets = {
        "workers": [
            "-target=google_compute_instance.flamenco_workers",
            "-target=random_id.worker",
        ],
        "manager": [
            "-target=google_compute_instance.flamenco_manager",
        ],
        "all": [],  # No targets = destroy all
    }

    if args.resource not in targets:
        print(f"Unknown resource: {args.resource}")
        print(f"Available resources: {', '.join(targets.keys())}")
        return 1

    tofu_args = ["destroy"] + targets[args.resource]
    return run_tofu(tofu_args, auto_approve=args.yes)


def cmd_recreate(args: argparse.Namespace) -> int:
    """Handle recreate commands (destroy + apply)."""
    args_copy = argparse.Namespace(**vars(args))
    result = cmd_destroy(args_copy)
    if result != 0:
        return result
    return run_tofu(["apply"], auto_approve=args.yes)


def cmd_status(args: argparse.Namespace) -> int:
    """Show infrastructure status."""
    return run_tofu(["output"])


def cmd_apply(args: argparse.Namespace) -> int:
    """Apply specific resources."""
    targets = {
        "firewall": [
            "-target=google_compute_firewall.flamenco_firewall",
        ],
        "all": [],  # No targets = apply all
    }

    if args.resource not in targets:
        print(f"Unknown resource: {args.resource}")
        print(f"Available resources: {', '.join(targets.keys())}")
        return 1

    tofu_args = ["apply"] + targets[args.resource]
    return run_tofu(tofu_args, auto_approve=args.yes)


def cmd_list(args: argparse.Namespace) -> int:
    """List all instances and their IPs."""
    ssh_user = get_ssh_user()

    print("Flamenco Manager:")
    manager_ip = get_tofu_output("flamenco_manager_public_ip")
    manager_private = get_tofu_output("flamenco_manager_private_ip")
    if manager_ip:
        print(f"  Public IP:  {manager_ip}")
        print(f"  Private IP: {manager_private}")
        print(f"  SSH: ssh {ssh_user}@{manager_ip}")
    else:
        print("  Not deployed")

    print("\nFlamenco Workers:")
    worker_ips = get_tofu_output("flamenco_workers_public_ips")
    worker_names = get_tofu_output("flamenco_workers_names")
    if worker_ips and worker_names:
        for i, (name, ip) in enumerate(zip(worker_names, worker_ips), 1):
            print(f"  [{i}] {name}: {ip}")
    else:
        print("  No workers deployed")

    return 0


def cmd_ssh(args: argparse.Namespace) -> int:
    """SSH into an instance."""
    ssh_user = get_ssh_user()

    if args.target == "manager":
        ip = get_tofu_output("flamenco_manager_public_ip")
        if not ip:
            print("Error: Could not get manager IP. Run 'tofu apply' first.")
            return 1
    else:
        ips = get_tofu_output("flamenco_workers_public_ips")
        if not ips:
            print("Error: Could not get worker IPs. Run 'tofu apply' first.")
            return 1
        try:
            idx = int(args.target) - 1
            if idx < 0 or idx >= len(ips):
                print(f"Error: Worker {args.target} not found. Available: 1-{len(ips)}")
                return 1
            ip = ips[idx]
        except ValueError:
            print(f"Error: Invalid worker number '{args.target}'")
            print("Use 'manager' or a worker number (1, 2, 3, ...)")
            return 1

    cmd = ["ssh", f"{ssh_user}@{ip}"]
    print(f"Connecting to {cmd[-1]}...")
    return subprocess.call(cmd)


def cmd_sync_renders(args: argparse.Namespace) -> int:
    """Sync rendered files from manager to local machine."""
    ssh_user = get_ssh_user()
    manager_ip = args.ip or get_tofu_output("flamenco_manager_public_ip")
    if not manager_ip:
        print("Error: Could not determine manager IP")
        print("Run 'tofu output' to check, or specify --ip manually")
        return 1

    local_path = Path(args.path).resolve()
    local_path.mkdir(parents=True, exist_ok=True)

    remote_src = f"{ssh_user}@{manager_ip}:/mnt/nfs-share/render/"

    cmd = [
        "rsync",
        "-avz",
        "--progress",
        "--ignore-existing",
        "-e", "ssh -o StrictHostKeyChecking=accept-new",
    ]

    if args.dry_run:
        cmd.append("--dry-run")

    cmd.extend([remote_src, f"{local_path}/"])

    print(f"Manager IP: {manager_ip}")
    print(f"Syncing renders from {remote_src} to {local_path}/")
    if args.dry_run:
        print("(dry run - no changes will be made)")
    print(f"Running: {' '.join(cmd)}")

    return subprocess.call(cmd)


def cmd_sync_cache(args: argparse.Namespace) -> int:
    """Sync a directory to the manager's NFS cache."""
    ssh_user = get_ssh_user()
    manager_ip = args.ip or get_tofu_output("flamenco_manager_public_ip")
    if not manager_ip:
        print("Error: Could not determine manager IP")
        print("Run 'tofu output' to check, or specify --ip manually")
        return 1

    local_path = Path(args.path).resolve()
    if not local_path.exists():
        print(f"Error: Path does not exist: {local_path}")
        return 1
    if not local_path.is_dir():
        print(f"Error: Path is not a directory: {local_path}")
        return 1

    remote_dest = f"{ssh_user}@{manager_ip}:/mnt/nfs-share/caches/shots/"

    cmd = [
        "rsync",
        "-avz",
        "--progress",
        "-e", "ssh -o StrictHostKeyChecking=accept-new",
    ]

    if args.dry_run:
        cmd.append("--dry-run")

    cmd.extend([
        f"{local_path}/",
        f"{remote_dest}{local_path.name}/",
    ])

    print(f"Manager IP: {manager_ip}")
    print(f"Syncing {local_path} to {remote_dest}{local_path.name}/")
    if args.dry_run:
        print("(dry run - no changes will be made)")
    print(f"Running: {' '.join(cmd)}")

    return subprocess.call(cmd)


def cmd_update_blender(args: argparse.Namespace) -> int:
    """Update Blender on the Flamenco Manager without rebuilding the VM."""
    ssh_user = get_ssh_user()
    manager_ip = args.ip or get_tofu_output("flamenco_manager_public_ip")
    if not manager_ip:
        print("Error: Could not get Flamenco Manager IP from tofu output")
        print("Run 'tofu apply' first, or specify --ip manually")
        return 1

    blender_url = args.url
    print(f"Updating Blender on Flamenco Manager ({manager_ip})...")
    print(f"URL: {blender_url}")

    remote_script = (
        "set -e\n"
        "echo 'Downloading Blender...'\n"
        f"wget -q '{blender_url}' -O /tmp/blender.tar.xz\n"
        "echo 'Installing...'\n"
        "sudo rm -rf /mnt/nfs-share/software/blender\n"
        "sudo mkdir -p /mnt/nfs-share/software/blender\n"
        "sudo tar -xJf /tmp/blender.tar.xz -C /mnt/nfs-share/software/blender --strip-components=1\n"
        "rm /tmp/blender.tar.xz\n"
        "sudo chmod -R 755 /mnt/nfs-share/software/blender\n"
        "/mnt/nfs-share/software/blender/blender --version\n"
    )

    cmd = [
        "ssh",
        "-o", "StrictHostKeyChecking=accept-new",
        f"{ssh_user}@{manager_ip}",
        "bash", "-s",
    ]

    print(f"Running: {' '.join(cmd)}")
    result = subprocess.run(cmd, input=remote_script, text=True)
    if result.returncode == 0:
        print("Done!")
    return result.returncode


def cmd_respawn(args: argparse.Namespace) -> int:
    """Respawn terminated spot workers."""
    print("Checking for terminated workers...")
    terminated = get_terminated_workers()

    if not terminated:
        print("No terminated workers found.")
        return 0

    print(f"Found {len(terminated)} terminated worker(s):")
    for instance in terminated:
        print(f"  - {instance['name']}")

    tainted_targets = []
    for instance in terminated:
        idx = get_worker_resource_index(instance["name"])
        if idx is not None:
            resource = f"google_compute_instance.flamenco_workers[{idx}]"
            random_resource = f"random_id.worker[{idx}]"
            print(f"Tainting {resource}...")
            subprocess.call(["tofu", "taint", resource])
            subprocess.call(["tofu", "taint", random_resource])
            tainted_targets.extend([
                f"-target={resource}",
                f"-target={random_resource}",
            ])
        else:
            print(f"Warning: Could not find tofu resource for {instance['name']}")

    if not tainted_targets:
        print("No resources to respawn.")
        return 0

    print(f"\nRespawning {len(tainted_targets) // 2} worker(s)...")
    return run_tofu(["apply"] + tainted_targets, auto_approve=args.yes)


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------

def main() -> int:
    parser = argparse.ArgumentParser(
        description="Manage Flamenco Orchestra GCP infrastructure"
    )
    parser.add_argument(
        "-y", "--yes",
        action="store_true",
        help="Auto-approve tofu commands"
    )
    subparsers = parser.add_subparsers(dest="command", required=True)

    # destroy
    destroy_parser = subparsers.add_parser("destroy", help="Destroy resources")
    destroy_parser.add_argument(
        "resource", choices=["workers", "manager", "all"],
        help="Resource to destroy"
    )
    destroy_parser.set_defaults(func=cmd_destroy)

    # recreate
    recreate_parser = subparsers.add_parser(
        "recreate", help="Recreate resources (destroy + apply)"
    )
    recreate_parser.add_argument(
        "resource", choices=["workers", "manager", "all"],
        help="Resource to recreate"
    )
    recreate_parser.set_defaults(func=cmd_recreate)

    # status
    status_parser = subparsers.add_parser(
        "status", help="Show infrastructure status (tofu output)"
    )
    status_parser.set_defaults(func=cmd_status)

    # apply
    apply_parser = subparsers.add_parser("apply", help="Apply specific resources")
    apply_parser.add_argument(
        "resource", choices=["firewall", "all"],
        help="Resource to apply"
    )
    apply_parser.set_defaults(func=cmd_apply)

    # list
    list_parser = subparsers.add_parser(
        "list", help="List all instances and their IPs"
    )
    list_parser.set_defaults(func=cmd_list)

    # ssh
    ssh_parser = subparsers.add_parser("ssh", help="SSH into an instance")
    ssh_parser.add_argument(
        "target", help="'manager' or worker number (1, 2, 3, ...)"
    )
    ssh_parser.set_defaults(func=cmd_ssh)

    # sync-renders
    sync_renders_parser = subparsers.add_parser(
        "sync-renders", help="Sync rendered files from manager to local machine"
    )
    sync_renders_parser.add_argument(
        "path", help="Local destination path for rendered files"
    )
    sync_renders_parser.add_argument(
        "-n", "--dry-run", action="store_true", help="Perform a dry run"
    )
    sync_renders_parser.add_argument(
        "--ip", help="Override the manager IP (default: from tofu output)"
    )
    sync_renders_parser.set_defaults(func=cmd_sync_renders)

    # sync-cache
    sync_cache_parser = subparsers.add_parser(
        "sync-cache", help="Sync a directory to the manager's NFS cache"
    )
    sync_cache_parser.add_argument(
        "path", help="Path to the directory to sync"
    )
    sync_cache_parser.add_argument(
        "-n", "--dry-run", action="store_true", help="Perform a dry run"
    )
    sync_cache_parser.add_argument(
        "--ip", help="Override the manager IP (default: from tofu output)"
    )
    sync_cache_parser.set_defaults(func=cmd_sync_cache)

    # update-blender
    update_blender_parser = subparsers.add_parser(
        "update-blender",
        help="Update Blender on the Flamenco Manager without rebuilding the VM"
    )
    update_blender_parser.add_argument(
        "url",
        help="Blender download URL (e.g. https://download.blender.org/release/Blender5.0/blender-5.0.0-linux-x64.tar.xz)"
    )
    update_blender_parser.add_argument(
        "--ip", help="Override the manager IP (default: from tofu output)"
    )
    update_blender_parser.set_defaults(func=cmd_update_blender)

    # respawn (GCP-specific: restart terminated spot workers)
    respawn_parser = subparsers.add_parser(
        "respawn", help="Respawn terminated spot workers"
    )
    respawn_parser.set_defaults(func=cmd_respawn)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
