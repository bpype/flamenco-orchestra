# Shared storage persistent disk
resource "google_compute_disk" "flamenco_storage" {
  name = "${var.project_name}-storage"
  type = "pd-ssd"
  zone = var.gcp_zone
  size = var.nfs_volume_size
}

# Flamenco Manager (also serves as NFS server)
resource "google_compute_instance" "flamenco_manager" {
  name         = "${var.project_name}-flamenco-manager"
  machine_type = var.nfs_server_machine_type
  zone         = var.gcp_zone

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2204-lts"
      size  = 20
      type  = "pd-standard"
    }
  }

  attached_disk {
    source      = google_compute_disk.flamenco_storage.id
    device_name = "flamenco-storage"
  }

  network_interface {
    network    = google_compute_network.vpc.id
    subnetwork = google_compute_subnetwork.subnet.id

    access_config {
      # Ephemeral public IP
    }
  }

  metadata = {
    ssh-keys = "${var.ssh_user}:${file(var.ssh_public_key_path)}"
  }

  metadata_startup_script = templatefile("${path.module}/cloud-init/flamenco-manager.sh", {
    volume_device = "/dev/disk/by-id/google-flamenco-storage"
  })

  tags = ["flamenco-manager"]

  service_account {
    scopes = ["cloud-platform"]
  }
}
