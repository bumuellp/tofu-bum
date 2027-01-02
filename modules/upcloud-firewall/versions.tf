terraform {
  required_version = ">= 1.9.0"
  required_providers {
    upcloud = {
      source = "UpCloudLtd/upcloud"
      # Older versions keep the ID of the old server in the state when the server is replaced,
      # so the next plan wants to create the rules again
      version = ">= 5.33.1"
    }
  }
}
