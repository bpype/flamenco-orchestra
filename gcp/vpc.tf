# VPC Network
resource "google_compute_network" "vpc" {
  name                    = "${var.project_name}-vpc"
  auto_create_subnetworks = false
}

# Subnet
resource "google_compute_subnetwork" "subnet" {
  name          = "${var.project_name}-subnet"
  ip_cidr_range = "10.0.0.0/16"
  region        = var.gcp_region
  network       = google_compute_network.vpc.id
}

# Fetch current public IP at runtime (for firewall rules)
data "http" "my_ip" {
  url = "https://ipv4.icanhazip.com"
}

locals {
  my_public_ip = "${chomp(data.http.my_ip.response_body)}/32"
  vpc_ip_range = google_compute_subnetwork.subnet.ip_cidr_range
}
