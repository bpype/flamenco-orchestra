variable "gcp_project_id" {
  description = "GCP project ID"
  type        = string
}

variable "gcp_region" {
  description = "GCP region for resources"
  type        = string
  default     = "us-central1"
}

variable "gcp_zone" {
  description = "GCP zone for compute instances"
  type        = string
  default     = "us-central1-a"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "flamenco-orchestra"
}

variable "nfs_server_machine_type" {
  description = "Machine type for NFS server"
  type        = string
  default     = "e2-standard-2"
}

variable "nfs_volume_size" {
  description = "NFS volume size in GB"
  type        = number
  default     = 2048
}

variable "worker_count" {
  description = "Number of CPU worker instances"
  type        = number
  default     = 5
}

variable "worker_machine_type" {
  description = "Machine type for CPU workers (e2-standard-8 for trial, n2-highcpu-16 or c3-highcpu-22 for production)"
  type        = string
  default     = "e2-standard-8"
}

variable "use_spot" {
  description = "Use Spot (preemptible) VMs for workers"
  type        = bool
  default     = true
}

variable "ssh_user" {
  description = "SSH username for instances"
  type        = string
  default     = "flamenco"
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
