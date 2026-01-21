# VPC Network
resource "hcloud_network" "vpc" {
  name     = "${var.project_name}-vpc"
  ip_range = "10.0.0.0/16"
}

# Subnet
resource "hcloud_network_subnet" "subnet" {
  network_id   = hcloud_network.vpc.id
  type         = "cloud"
  network_zone = "eu-central"
  ip_range     = "10.0.0.0/16"
}
