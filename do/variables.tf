variable "do_token" {
  description = "DigitalOcean API token"
  type        = string
  sensitive   = true
}

variable "region" {
  description = "DigitalOcean region for all resources"
  type        = string
  default     = "nyc3"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "flamenco-orchestra"
}

variable "do_project_name" {
  description = "DigitalOcean project name for organizing resources"
  type        = string
  default     = "flamenco-orchestra"
}

variable "ssh_key_name" {
  description = "Name for the SSH key in DigitalOcean"
  type        = string
  default     = "flamenco-key"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key file"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "nfs_server_size" {
  description = "Droplet size for NFS server"
  type        = string
  default     = "s-4vcpu-8gb"
}

variable "nfs_volume_size" {
  description = "NFS volume size in GB (2TB = 2048 GB)"
  type        = number
  default     = 2048
}

variable "gpu_worker_count" {
  description = "Number of GPU worker droplets to create"
  type        = number
  default     = 5
}

variable "gpu_worker_size" {
  description = "GPU droplet size (L40S)"
  type        = string
  default     = "gd-gpu-l40s-1"
}

variable "allowed_ssh_sources" {
  description = "CIDR blocks allowed to SSH into droplets"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "allowed_web_sources" {
  description = "Additional CIDR blocks allowed to access Flamenco Manager web interface (port 8080)"
  type        = list(string)
  default     = []
}

variable "existing_vpc_id" {
  description = "ID of an existing VPC to use. If not provided, a new VPC will be created."
  type        = string
  default     = null
}
