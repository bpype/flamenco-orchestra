# Fetch all SSH keys from DigitalOcean account
data "digitalocean_ssh_keys" "all" {}

# Filter SSH key by name
locals {
  matching_keys = [for key in data.digitalocean_ssh_keys.all.ssh_keys : key if key.name == var.ssh_key_name]
  ssh_key_id    = length(local.matching_keys) > 0 ? local.matching_keys[0].id : null
}

# Create outputs to reference in other resources
#output "debug_ssh_keys" {
#  value = data.digitalocean_ssh_keys.all.ssh_keys
#}
