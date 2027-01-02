terraform {
  required_version = ">= 1.6.0"
  required_providers {
    upcloud = {
      source = "UpCloudLtd/upcloud"
      # The first version that can set the storage tier of a template
      version = ">= 5.17.0"
    }
  }
}
