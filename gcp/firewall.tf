# Allow SSH from allowed sources
resource "google_compute_firewall" "allow_ssh" {
  name    = "${var.project_name}-allow-ssh"
  network = google_compute_network.vpc.id

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = var.allowed_ssh_sources
  target_tags   = ["flamenco-manager", "flamenco-worker"]
}

# Allow NFS traffic within VPC
resource "google_compute_firewall" "allow_nfs" {
  name    = "${var.project_name}-allow-nfs"
  network = google_compute_network.vpc.id

  allow {
    protocol = "tcp"
    ports    = ["2049", "111", "20048", "20049", "32803"]
  }

  allow {
    protocol = "udp"
    ports    = ["111", "20048", "20049", "32769"]
  }

  source_ranges = [local.vpc_ip_range]
  target_tags   = ["flamenco-manager"]
}

# Allow Flamenco Manager web interface (VPC + local machine)
resource "google_compute_firewall" "allow_flamenco_manager" {
  name    = "${var.project_name}-allow-flamenco-manager"
  network = google_compute_network.vpc.id

  allow {
    protocol = "tcp"
    ports    = ["8080"]
  }

  source_ranges = [local.vpc_ip_range, local.my_public_ip]
  target_tags   = ["flamenco-manager"]
}

# Allow internal communication between workers and manager
resource "google_compute_firewall" "allow_internal" {
  name    = "${var.project_name}-allow-internal"
  network = google_compute_network.vpc.id

  allow {
    protocol = "icmp"
  }

  allow {
    protocol = "tcp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "udp"
    ports    = ["0-65535"]
  }

  source_ranges = [local.vpc_ip_range]
  target_tags   = ["flamenco-manager", "flamenco-worker"]
}

# Allow outbound traffic (default in GCP but explicit for clarity)
resource "google_compute_firewall" "allow_egress" {
  name      = "${var.project_name}-allow-egress"
  network   = google_compute_network.vpc.id
  direction = "EGRESS"

  allow {
    protocol = "all"
  }

  destination_ranges = ["0.0.0.0/0"]
}
