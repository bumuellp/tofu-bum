terraform {
  required_version = ">= 1.6.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.117.0"
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = true

  # Proxmox allows privileged containers, device passthrough and bind mounts only for a real root@pam login, never for
  # an API token. The provider gets a short-lived root ticket over SSH for these calls.
  ssh {
    agent       = true
    username    = "root"
    root_ticket = true
  }
}
