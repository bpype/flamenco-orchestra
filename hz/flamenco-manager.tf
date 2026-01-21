# Shared storage volume
resource "hcloud_volume" "flamenco_storage" {
  name     = "${var.project_name}-storage"
  size     = var.nfs_volume_size
  location = var.location
  format   = "ext4"
}

# Flamenco Manager (also serves as NFS server)
resource "hcloud_server" "flamenco_manager" {
  name        = "flamenco-manager"
  server_type = var.manager_server_type
  image       = "ubuntu-22.04"
  location    = var.location
  ssh_keys    = [hcloud_ssh_key.default.id]

  user_data = templatefile("${path.module}/cloud-init/flamenco-manager.sh", {
    volume_id = hcloud_volume.flamenco_storage.id
  })

  public_net {
    ipv4_enabled = true
    ipv6_enabled = false
  }
}

resource "hcloud_server_network" "manager_network" {
  server_id  = hcloud_server.flamenco_manager.id
  network_id = hcloud_network.vpc.id
  ip         = "10.0.0.4"

  depends_on = [hcloud_network_subnet.subnet]
}

resource "hcloud_volume_attachment" "storage_attachment" {
  volume_id = hcloud_volume.flamenco_storage.id
  server_id = hcloud_server.flamenco_manager.id
  automount = true
}
