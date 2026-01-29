# Static external IP for Flamenco Manager
resource "google_compute_address" "flamenco_manager" {
  name   = "${var.project_name}-manager-ip"
  region = var.gcp_region
}

# Static internal IP for Flamenco Manager (ensures workers can always reach it)
resource "google_compute_address" "flamenco_manager_internal" {
  name         = "${var.project_name}-manager-internal-ip"
  region       = var.gcp_region
  address_type = "INTERNAL"
  subnetwork   = google_compute_subnetwork.subnet.id
  address      = "10.0.0.111"
}

# Shared storage persistent disk
resource "google_compute_disk" "flamenco_storage" {
  name = "${var.project_name}-storage"
  type = "pd-ssd"
  zone = var.gcp_zone
  size = var.nfs_volume_size
}

# Flamenco Manager (also serves as NFS server)
resource "google_compute_instance" "flamenco_manager" {
  name         = "flamenco-manager"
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
    network_ip = google_compute_address.flamenco_manager_internal.address

    access_config {
      nat_ip = google_compute_address.flamenco_manager.address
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
