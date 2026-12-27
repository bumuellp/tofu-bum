variable "root" {
  description = "Folder that the patterns in files start from"
  type        = string
}

variable "files" {
  description = "Patterns of all files that affect the image, relative to root (fileset syntax, \"../\" is allowed)"
  type        = list(string)
  default     = ["**"]

  # A pattern with a typo would otherwise leave its files out of the hash, and outdated images look current
  validation {
    condition     = length(var.files) > 0 && alltrue([for pattern in var.files : length(fileset(var.root, pattern)) > 0])
    error_message = "Every pattern in files must match at least one file below root."
  }
}

variable "settings" {
  description = "Values that affect the image, with the names of the Packer variables that receive them"
  type        = any
  default     = {}

  validation {
    condition     = can(keys(var.settings)) && !can(var.settings.config_hash)
    error_message = "settings must be an object without config_hash, because the module adds it."
  }
}
