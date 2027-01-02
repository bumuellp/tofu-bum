terraform {
  required_version = ">= 1.9.0"
  required_providers {
    upcloud = {
      source = "UpCloudLtd/upcloud"
      # Older versions don't create the rules again when the server is replaced
      version = ">= 5.33.1"
    }
  }
}
