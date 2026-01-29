output "flamenco_manager_public_ip" {
  description = "Public (reserved) IP address of the Flamenco Manager"
  value       = digitalocean_reserved_ip.flamenco_manager.ip_address
}

output "flamenco_manager_private_ip" {
  description = "Private IP address of the Flamenco Manager (used for NFS traffic)"
  value       = digitalocean_droplet.flamenco_manager.ipv4_address_private
}

output "flamenco_manager_url" {
  description = "URL to access Flamenco Manager web interface"
  value       = "http://${digitalocean_reserved_ip.flamenco_manager.ip_address}:8080"
}

output "storage_volume_id" {
  description = "ID of the storage volume"
  value       = digitalocean_volume.flamenco_storage.id
}

output "storage_volume_size" {
  description = "Size of the storage volume in GB"
  value       = digitalocean_volume.flamenco_storage.size
}

output "flamenco_workers_public_ips" {
  description = "Public IP addresses of all Flamenco Workers"
  value       = digitalocean_droplet.flamenco_workers[*].ipv4_address
}

output "flamenco_workers_private_ips" {
  description = "Private IP addresses of all Flamenco Workers"
  value       = digitalocean_droplet.flamenco_workers[*].ipv4_address_private
}

output "flamenco_workers_names" {
  description = "Hostnames of all Flamenco Workers"
  value       = digitalocean_droplet.flamenco_workers[*].name
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = local.vpc_id
}

output "vpc_ip_range" {
  description = "IP range of the VPC"
  value       = local.vpc_ip_range
}

output "ssh_connection_flamenco_manager" {
  description = "SSH command to connect to Flamenco Manager"
  value       = "ssh root@${digitalocean_reserved_ip.flamenco_manager.ip_address}"
}

output "ssh_connection_flamenco_workers" {
  description = "SSH commands to connect to Flamenco Workers"
  value = [
    for worker in digitalocean_droplet.flamenco_workers :
    "ssh root@${worker.ipv4_address}"
  ]
}

output "nfs_mount_point" {
  description = "NFS mount point on all workers"
  value       = "/mnt/nfs-share"
}

output "summary" {
  description = "Quick summary of the infrastructure"
  value = {
    flamenco_manager  = digitalocean_reserved_ip.flamenco_manager.ip_address
    storage_size_gb   = digitalocean_volume.flamenco_storage.size
    worker_count      = var.gpu_worker_count
    worker_type       = var.gpu_worker_size
    region            = var.region
  }
}
