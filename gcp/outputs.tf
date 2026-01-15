output "flamenco_manager_public_ip" {
  description = "Public IP address of the Flamenco Manager"
  value       = google_compute_instance.flamenco_manager.network_interface[0].access_config[0].nat_ip
}

output "flamenco_manager_private_ip" {
  description = "Private IP address of the Flamenco Manager (used for NFS traffic)"
  value       = google_compute_instance.flamenco_manager.network_interface[0].network_ip
}

output "flamenco_manager_url" {
  description = "URL to access Flamenco Manager web interface"
  value       = "http://${google_compute_instance.flamenco_manager.network_interface[0].access_config[0].nat_ip}:8080"
}

output "storage_volume_id" {
  description = "ID of the storage disk"
  value       = google_compute_disk.flamenco_storage.id
}

output "storage_volume_size" {
  description = "Size of the storage disk in GB"
  value       = google_compute_disk.flamenco_storage.size
}

output "flamenco_workers_public_ips" {
  description = "Public IP addresses of all Flamenco Workers"
  value       = google_compute_instance.flamenco_workers[*].network_interface[0].access_config[0].nat_ip
}

output "flamenco_workers_private_ips" {
  description = "Private IP addresses of all Flamenco Workers"
  value       = google_compute_instance.flamenco_workers[*].network_interface[0].network_ip
}

output "flamenco_workers_names" {
  description = "Names of all Flamenco Workers"
  value       = google_compute_instance.flamenco_workers[*].name
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = google_compute_network.vpc.id
}

output "vpc_ip_range" {
  description = "IP range of the subnet"
  value       = local.vpc_ip_range
}

output "ssh_connection_flamenco_manager" {
  description = "SSH command to connect to Flamenco Manager"
  value       = "ssh ${var.ssh_user}@${google_compute_instance.flamenco_manager.network_interface[0].access_config[0].nat_ip}"
}

output "ssh_connection_flamenco_workers" {
  description = "SSH commands to connect to Flamenco Workers"
  value = [
    for worker in google_compute_instance.flamenco_workers :
    "ssh ${var.ssh_user}@${worker.network_interface[0].access_config[0].nat_ip}"
  ]
}

output "nfs_mount_point" {
  description = "NFS mount point on all workers"
  value       = "/mnt/nfs-share"
}

output "summary" {
  description = "Quick summary of the infrastructure"
  value = {
    flamenco_manager  = google_compute_instance.flamenco_manager.network_interface[0].access_config[0].nat_ip
    storage_size_gb   = google_compute_disk.flamenco_storage.size
    worker_count      = var.worker_count
    worker_type       = var.worker_machine_type
    use_spot          = var.use_spot
    region            = var.gcp_region
    zone              = var.gcp_zone
  }
}
