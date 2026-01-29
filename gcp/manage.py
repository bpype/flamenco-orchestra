#!/usr/bin/env python3
"""Management script for Flamenco Orchestra GCP infrastructure."""

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path


def get_gcp_project_id() -> str | None:
    """Read gcp_project_id from terraform.tfvars."""
    tfvars_path = Path(__file__).parent / "terraform.tfvars"
    if not tfvars_path.exists():
        return None

    content = tfvars_path.read_text()
    match = re.search(r'gcp_project_id\s*=\s*"([^"]+)"', content)
    return match.group(1) if match else None


def get_gcloud_env() -> dict:
    """Get environment variables for gcloud commands."""
    env = os.environ.copy()
    project_id = get_gcp_project_id()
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


def get_terminated_workers() -> list[dict]:
    """Get list of terminated worker instances from GCP."""
    result = run_cmd([
        "gcloud", "compute", "instances", "list",
        "--filter=name~^worker- AND status=TERMINATED",
        "--format=json"
    ], capture=True)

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

    # Find all worker resources and check which one matches
    for line in result.stdout.strip().split("\n"):
        if line.startswith("google_compute_instance.flamenco_workers["):
            # Extract index
            idx = int(line.split("[")[1].split("]")[0])
            # Check if this resource matches the instance name
            show_result = subprocess.run(
                ["tofu", "state", "show", line],
                capture_output=True, text=True
            )
            # Match name with flexible whitespace
            if re.search(rf'name\s*=\s*"{re.escape(instance_name)}"', show_result.stdout):
                return idx

    return None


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
    # First destroy
    args_copy = argparse.Namespace(**vars(args))
    result = cmd_destroy(args_copy)
    if result != 0:
        return result

    # Then apply
    return run_tofu(["apply"], auto_approve=args.yes)


def cmd_status(args: argparse.Namespace) -> int:
    """Show infrastructure status."""
    return run_tofu(["output"])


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

    # Find and taint the corresponding tofu resources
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

    # Apply only the tainted resources
    print(f"\nRespawning {len(tainted_targets) // 2} worker(s)...")
    return run_tofu(["apply"] + tainted_targets, auto_approve=args.yes)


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

    # destroy command
    destroy_parser = subparsers.add_parser(
        "destroy",
        help="Destroy resources"
    )
    destroy_parser.add_argument(
        "resource",
        choices=["workers", "manager", "all"],
        help="Resource to destroy"
    )
    destroy_parser.set_defaults(func=cmd_destroy)

    # recreate command
    recreate_parser = subparsers.add_parser(
        "recreate",
        help="Recreate resources (destroy + apply)"
    )
    recreate_parser.add_argument(
        "resource",
        choices=["workers", "manager", "all"],
        help="Resource to recreate"
    )
    recreate_parser.set_defaults(func=cmd_recreate)

    # status command
    status_parser = subparsers.add_parser(
        "status",
        help="Show infrastructure status"
    )
    status_parser.set_defaults(func=cmd_status)

    # respawn command
    respawn_parser = subparsers.add_parser(
        "respawn",
        help="Respawn terminated spot workers"
    )
    respawn_parser.set_defaults(func=cmd_respawn)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
