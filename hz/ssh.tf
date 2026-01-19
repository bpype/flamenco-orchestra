resource "hcloud_ssh_key" "default" {
  name       = "flamenco-orchestra-key"
  public_key = file(var.ssh_public_key_path)
}
