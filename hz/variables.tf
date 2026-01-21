variable "hcloud_token" {
  description = "Hetzner Cloud API token"
  type        = string
  sensitive   = true
}

variable "location" {
  description = "Hetzner Cloud location for resources"
  type        = string
  default     = "eu-central"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "flamenco-orchestra"
}

variable "manager_server_type" {
  description = "Server type for Flamenco Manager"
  type        = string
  default     = "cpx21" # 3 vCPU, 4 GB RAM
}

variable "nfs_volume_size" {
  description = "NFS volume size in GB"
  type        = number
  default     = 100
}

variable "worker_count" {
  description = "Number of CPU worker instances"
  type        = number
  default     = 5
}

variable "worker_server_type" {
  description = "Server type for CPU workers"
  type        = string
  default     = "cpx21" # 3 vCPU, 4 GB RAM
}

variable "ssh_user" {
  description = "SSH username for instances"
  type        = string
  default     = "root"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key file"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "allowed_ssh_sources" {
  description = "CIDR blocks allowed to SSH into instances"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}
