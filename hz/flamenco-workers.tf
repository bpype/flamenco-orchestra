# Flamenco Workers (CPU rendering nodes)
resource "hcloud_server" "flamenco_workers" {
  count       = var.worker_count
  name        = "${var.project_name}-flamenco-worker-${count.index + 1}"
  server_type = var.worker_server_type
  image       = "ubuntu-22.04"
  location    = var.location
  ssh_keys    = [hcloud_ssh_key.default.id]

  network {
    network_id = hcloud_network.vpc.id
  }

  user_data = templatefile("${path.module}/cloud-init/flamenco-worker.sh", {
    nfs_server_ip = hcloud_server.flamenco_manager.network[0].ip
  })

  public_net {
    ipv4_enabled = true
    ipv6_enabled = false
  }

  depends_on = [
    hcloud_server.flamenco_manager
  ]
}
