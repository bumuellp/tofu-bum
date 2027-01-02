variable "name" {
  description = "Hostname and title of the UpCloud server"
  type        = string
}

variable "plan" {
  description = "UpCloud server plan (list them with `upctl server plans`)"
  type        = string
  default     = "PREMIUM-1xCPU-1GB"
}

variable "template" {
  description = "UUID of a public or custom template, or the name of a public one (list them with `upctl storage list --template`)"
  type        = string
  default     = "Ubuntu Server 24.04 LTS (Noble Numbat)"
}

variable "zone" {
  description = "UpCloud zone (e.g. de-fra1, list them with `upctl zone list`)"
  type        = string
  default     = "de-fra1"
}

variable "disk_size" {
  description = "Size of the disk in GB (10 to 2048), or null for the default of UpCloud"
  type        = number
  default     = null
}

variable "disk_tier" {
  description = "Storage tier of the disk (e.g. maxiops, standard, hdd), or null for the default of UpCloud"
  type        = string
  default     = null
}

variable "user_data" {
  description = "Cloud-Init user data script, as plain text"
  type        = string
  default     = ""

  # The server would start, but without its configuration. All gzip files in Base64 start like this.
  validation {
    condition     = !startswith(coalesce(var.user_data, "-"), "H4sI")
    error_message = "user_data must not come from base64gzip(), because cloud-init doesn't decode it at UpCloud. Compress large write_files entries with encoding gz+b64 instead."
  }
}

variable "firewall" {
  description = "Whether the firewall is on. Without it, the rules of the upcloud-firewall module have no effect"
  type        = bool
  default     = true
  # With null, UpCloud would decide
  nullable = false
}

variable "ssh_keys" {
  description = "List of public SSH keys to inject into the server (the keys themselves, not IDs or names)"
  type        = list(string)
  default     = []
}

variable "labels" {
  description = "Labels to apply to the server"
  type        = map(string)
  default     = {}
}
