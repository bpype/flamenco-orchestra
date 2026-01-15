# Flamenco Workers (CPU rendering nodes)
resource "google_compute_instance" "flamenco_workers" {
  count        = var.worker_count
  name         = "${var.project_name}-flamenco-worker-${count.index + 1}"
  machine_type = var.worker_machine_type
  zone         = var.gcp_zone

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2204-lts"
      size  = 50
      type  = "pd-ssd"
    }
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

  metadata_startup_script = templatefile("${path.module}/cloud-init/flamenco-worker.sh", {
    nfs_server_ip = google_compute_instance.flamenco_manager.network_interface[0].network_ip
  })

  tags = ["flamenco-worker"]

  # Spot (preemptible) configuration
  dynamic "scheduling" {
    for_each = var.use_spot ? [1] : []
    content {
      preemptible                 = true
      automatic_restart           = false
      provisioning_model          = "SPOT"
      instance_termination_action = "STOP"
    }
  }

  dynamic "scheduling" {
    for_each = var.use_spot ? [] : [1]
    content {
      automatic_restart = true
    }
  }

  service_account {
    scopes = ["cloud-platform"]
  }

  depends_on = [
    google_compute_instance.flamenco_manager
  ]
}
