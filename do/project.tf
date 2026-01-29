# DigitalOcean Project for organizing resources
resource "digitalocean_project" "flamenco" {
  name        = var.do_project_name
  description = "Flamenco render farm infrastructure"
  purpose     = "Service or API"
  environment = "Production"
}

# Assign all resources to the project
resource "digitalocean_project_resources" "flamenco" {
  project = digitalocean_project.flamenco.id
  resources = concat(
    # Manager droplet
    [digitalocean_droplet.flamenco_manager.urn],
    # Reserved IP
    [digitalocean_reserved_ip.flamenco_manager.urn],
    # Storage volume
    [digitalocean_volume.flamenco_storage.urn],
    # Worker droplets
    digitalocean_droplet.flamenco_workers[*].urn,
  )
}
