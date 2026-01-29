#!/usr/bin/env python3
"""Sync a local directory to the Flamenco Manager NFS cache."""

import argparse
import json
import subprocess
import sys
from pathlib import Path


def get_manager_ip() -> str | None:
    """Get the Flamenco Manager IP from tofu output."""
    result = subprocess.run(
        ["tofu", "output", "-json", "flamenco_manager_public_ip"],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        print(f"Error getting manager IP: {result.stderr}")
        return None

    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError:
        print(f"Error parsing tofu output: {result.stdout}")
        return None


def sync_directory(local_path: str, manager_ip: str, dry_run: bool = False) -> int:
    """Sync a local directory to the manager's NFS cache."""
    local_path = Path(local_path).resolve()

    if not local_path.exists():
        print(f"Error: Path does not exist: {local_path}")
        return 1

    if not local_path.is_dir():
        print(f"Error: Path is not a directory: {local_path}")
        return 1

    remote_dest = f"root@{manager_ip}:/mnt/nfs-share/caches/"

    cmd = [
        "rsync",
        "-avz",
        "--progress",
        "-e", "ssh -o StrictHostKeyChecking=accept-new",
    ]

    if dry_run:
        cmd.append("--dry-run")

    # Ensure trailing slash to sync contents into destination
    cmd.extend([
        f"{local_path}/",
        f"{remote_dest}{local_path.name}/",
    ])

    print(f"Syncing {local_path} to {remote_dest}{local_path.name}/")
    if dry_run:
        print("(dry run - no changes will be made)")
    print(f"Running: {' '.join(cmd)}")

    return subprocess.call(cmd)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Sync a local directory to Flamenco Manager NFS cache"
    )
    parser.add_argument(
        "path",
        help="Absolute path to the directory to sync"
    )
    parser.add_argument(
        "-n", "--dry-run",
        action="store_true",
        help="Perform a dry run (show what would be transferred)"
    )
    parser.add_argument(
        "--ip",
        help="Override the manager IP (default: from tofu output)"
    )

    args = parser.parse_args()

    manager_ip = args.ip or get_manager_ip()
    if not manager_ip:
        print("Error: Could not determine manager IP")
        print("Run 'tofu output' to check, or specify --ip manually")
        return 1

    print(f"Manager IP: {manager_ip}")
    return sync_directory(args.path, manager_ip, dry_run=args.dry_run)


if __name__ == "__main__":
    sys.exit(main())
