# Reserved (static) IP for Flamenco Manager
resource "digitalocean_reserved_ip" "flamenco_manager" {
  region = var.region
}

resource "digitalocean_reserved_ip_assignment" "flamenco_manager" {
  ip_address = digitalocean_reserved_ip.flamenco_manager.ip_address
  droplet_id = digitalocean_droplet.flamenco_manager.id
}

# Shared storage volume for Flamenco Manager
resource "digitalocean_volume" "flamenco_storage" {
  region                  = var.region
  name                    = "${var.project_name}-storage"
  size                    = var.nfs_volume_size
  initial_filesystem_type = "ext4"
  description             = "Shared storage for Flamenco render farm"
}

# Flamenco Manager (also serves as NFS server)
resource "digitalocean_droplet" "flamenco_manager" {
  image      = "ubuntu-22-04-x64"
  name       = "flamenco-manager"
  region     = var.region
  size       = var.nfs_server_size
  vpc_uuid   = local.vpc_id
  ssh_keys   = [local.ssh_key_id]
  monitoring = true

  user_data = templatefile("${path.module}/cloud-init/flamenco-manager.yaml", {
    volume_device = "/dev/disk/by-id/scsi-0DO_Volume_${digitalocean_volume.flamenco_storage.name}"
  })

  tags = ["flamenco-manager", var.project_name]
}

resource "digitalocean_volume_attachment" "flamenco_storage" {
  droplet_id = digitalocean_droplet.flamenco_manager.id
  volume_id  = digitalocean_volume.flamenco_storage.id
}
