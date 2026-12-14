variable "enable_host2" {
  description = "Create a second Pritunl host and its public subnet in eu-central-1b."
  type        = bool
  default     = false
}

variable "bootstrap_http" {
  description = "Temporarily allow outbound HTTP for AlmaLinux package mirrors during installation."
  type        = bool
  default     = false
}

variable "pritunl_api_token" {
  type      = string
  sensitive = true
  ephemeral = true
}

variable "pritunl_api_secret" {
  type      = string
  sensitive = true
  ephemeral = true
}

variable "pritunl_host1_id" {
  description = "Pritunl host UUID from the HA cluster, not its EC2 instance ID."
  type        = string
  validation {
    condition     = can(regex("^[a-f0-9]{32}$", var.pritunl_host1_id))
    error_message = "Use the HA host ID returned by pritunl get-host-id."
  }
}
