# Flamenco Workers (CPU rendering nodes)
resource "hcloud_server" "flamenco_workers" {
  count       = var.worker_count
  name        = "flamenco-worker-${count.index + 1}"
  server_type = var.worker_server_type
  image       = "ubuntu-22.04"
  location    = var.location
  ssh_keys    = [hcloud_ssh_key.default.id]

  user_data = templatefile("${path.module}/cloud-init/flamenco-worker.sh", {
    nfs_server_ip = hcloud_server_network.manager_network.ip
  })

  public_net {
    ipv4_enabled = true
    ipv6_enabled = false
  }

  depends_on = [
    hcloud_server.flamenco_manager
  ]
}

resource "hcloud_server_network" "worker_networks" {
  count      = var.worker_count
  server_id  = hcloud_server.flamenco_workers[count.index].id
  network_id = hcloud_network.vpc.id

  depends_on = [hcloud_network_subnet.subnet]
}
