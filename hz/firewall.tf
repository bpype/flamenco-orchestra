resource "hcloud_firewall" "default" {
  name = "${var.project_name}-firewall"

  # Allow SSH from allowed sources
  rule {
    direction  = "in"
    protocol   = "tcp"
    port       = "22"
    source_ips = var.allowed_ssh_sources
  }

  # Allow Flamenco Manager web interface from anywhere
  rule {
    direction  = "in"
    protocol   = "tcp"
    port       = "8080"
    source_ips = ["0.0.0.0/0", "::/0"]
  }

  # Allow all internal traffic within the VPC
  rule {
    direction  = "in"
    protocol   = "tcp"
    port       = "any"
    source_ips = [hcloud_network_subnet.subnet.ip_range]
  }
  rule {
    direction  = "in"
    protocol   = "udp"
    port       = "any"
    source_ips = [hcloud_network_subnet.subnet.ip_range]
  }
  rule {
    direction  = "in"
    protocol   = "icmp"
    source_ips = [hcloud_network_subnet.subnet.ip_range]
  }

  resource "hcloud_firewall_attachment" "fw_attachment" {
    firewall_id = hcloud_firewall.default.id
    server_ids = concat(
      [hcloud_server.flamenco_manager.id],
      [for worker in hcloud_server.flamenco_workers : worker.id]
    )
  }
}
