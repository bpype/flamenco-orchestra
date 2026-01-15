# Flamenco Workers (GPU rendering nodes)
resource "digitalocean_droplet" "flamenco_workers" {
  count    = var.gpu_worker_count
  image    = "ubuntu-22-04-x64"
  name     = "${var.project_name}-flamenco-worker-${count.index + 1}"
  region   = var.region
  size     = var.gpu_worker_size
  vpc_uuid   = local.vpc_id
  ssh_keys   = [local.ssh_key_id]
  monitoring = true

  user_data = templatefile("${path.module}/cloud-init/flamenco-worker.yaml", {
    nfs_server_ip = digitalocean_droplet.flamenco_manager.ipv4_address_private
  })

  tags = ["flamenco-worker", var.project_name]

  # Wait for Flamenco Manager to be fully configured before starting workers
  depends_on = [
    digitalocean_droplet.flamenco_manager,
    digitalocean_volume_attachment.flamenco_storage
  ]
}
