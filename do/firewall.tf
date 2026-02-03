# Fetch current public IP at runtime
data "http" "my_ip" {
  url = "https://ipv4.icanhazip.com"
}

locals {
  my_public_ip = "${chomp(data.http.my_ip.response_body)}/32"
}

resource "digitalocean_firewall" "flamenco_manager" {
  name = "${var.project_name}-flamenco-manager-fw"

  droplet_ids = [digitalocean_droplet.flamenco_manager.id]

  # SSH access from allowed sources
  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.allowed_ssh_sources
  }

  # NFS port from VPC only
  inbound_rule {
    protocol         = "tcp"
    port_range       = "2049"
    source_addresses = [local.vpc_ip_range]
  }

  # RPC portmapper (required for NFSv3) - TCP
  inbound_rule {
    protocol         = "tcp"
    port_range       = "111"
    source_addresses = [local.vpc_ip_range]
  }

  # RPC portmapper (required for NFSv3) - UDP
  inbound_rule {
    protocol         = "udp"
    port_range       = "111"
    source_addresses = [local.vpc_ip_range]
  }

  # NFS mountd (required for showmount and mount operations)
  inbound_rule {
    protocol         = "tcp"
    port_range       = "20048"
    source_addresses = [local.vpc_ip_range]
  }

  inbound_rule {
    protocol         = "udp"
    port_range       = "20048"
    source_addresses = [local.vpc_ip_range]
  }

  # NFS statd (required for file locking)
  inbound_rule {
    protocol         = "tcp"
    port_range       = "20049"
    source_addresses = [local.vpc_ip_range]
  }

  inbound_rule {
    protocol         = "udp"
    port_range       = "20049"
    source_addresses = [local.vpc_ip_range]
  }

  # NFS lockd
  inbound_rule {
    protocol         = "tcp"
    port_range       = "32803"
    source_addresses = [local.vpc_ip_range]
  }

  inbound_rule {
    protocol         = "udp"
    port_range       = "32769"
    source_addresses = [local.vpc_ip_range]
  }

  # Flamenco Manager web interface (VPC + local machine + additional sources)
  inbound_rule {
    protocol         = "tcp"
    port_range       = "8080"
    source_addresses = distinct(concat(
      [local.vpc_ip_range, local.my_public_ip],
      var.allowed_web_sources
    ))
  }

  # Allow all outbound traffic
  outbound_rule {
    protocol              = "tcp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "udp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "icmp"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}

resource "digitalocean_firewall" "flamenco_workers" {
  name = "${var.project_name}-flamenco-workers-fw"

  droplet_ids = digitalocean_droplet.flamenco_workers[*].id

  # SSH access from allowed sources
  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.allowed_ssh_sources
  }

  # Allow all outbound traffic (includes NFS client traffic)
  outbound_rule {
    protocol              = "tcp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "udp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "icmp"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}
