output "hash" {
  description = "Identifies the content of an image built from these files and settings (16 hex characters)"
  value       = local.hash
}

output "packer_variables" {
  description = "Values for Packer: all settings, plus the hash as config_hash"
  value       = merge(var.settings, { config_hash = local.hash })
}
