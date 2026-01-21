output "flamenco_manager_public_ip" {
  description = "Public IP address of the Flamenco Manager"
  value       = hcloud_server.flamenco_manager.ipv4_address
}

output "flamenco_manager_private_ip" {
  description = "Private IP address of the Flamenco Manager (used for NFS traffic)"
  value       = one(hcloud_server.flamenco_manager.network).ip
}

output "flamenco_manager_url" {
  description = "URL to access Flamenco Manager web interface"
  value       = "http://${hcloud_server.flamenco_manager.ipv4_address}:8080"
}

output "storage_volume_id" {
  description = "ID of the storage volume"
  value       = hcloud_volume.flamenco_storage.id
}

output "storage_volume_size" {
  description = "Size of the storage volume in GB"
  value       = hcloud_volume.flamenco_storage.size
}

output "flamenco_workers_public_ips" {
  description = "Public IP addresses of all Flamenco Workers"
  value       = hcloud_server.flamenco_workers[*].ipv4_address
}

output "flamenco_workers_private_ips" {
  description = "Private IP addresses of all Flamenco Workers"
  value       = [for worker in hcloud_server.flamenco_workers : one(worker.network).ip]
}

output "flamenco_workers_names" {
  description = "Names of all Flamenco Workers"
  value       = hcloud_server.flamenco_workers[*].name
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = hcloud_network.vpc.id
}

output "vpc_ip_range" {
  description = "IP range of the subnet"
  value       = hcloud_network_subnet.subnet.ip_range
}

output "ssh_connection_flamenco_manager" {
  description = "SSH command to connect to Flamenco Manager"
  value       = "ssh ${var.ssh_user}@${hcloud_server.flamenco_manager.ipv4_address}"
}

output "ssh_connection_flamenco_workers" {
  description = "SSH commands to connect to Flamenco Workers"
  value = [
    for worker in hcloud_server.flamenco_workers :
    "ssh ${var.ssh_user}@${worker.ipv4_address}"
  ]
}

output "nfs_mount_point" {
  description = "NFS mount point on all workers"
  value       = "/mnt/nfs-share"
}

output "summary" {
  description = "Quick summary of the infrastructure"
  value = {
    flamenco_manager = hcloud_server.flamenco_manager.ipv4_address
    storage_size_gb  = hcloud_volume.flamenco_storage.size
    worker_count     = var.worker_count
    worker_type      = var.worker_server_type
    location         = var.location
  }
}
