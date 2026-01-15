# Look up existing VPC by name
data "digitalocean_vpc" "existing" {
  name = "${var.project_name}-vpc-${var.region}"
}

locals {
  vpc_id       = data.digitalocean_vpc.existing.id
  vpc_ip_range = data.digitalocean_vpc.existing.ip_range
}
