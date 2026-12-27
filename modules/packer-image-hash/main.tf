locals {
  files = toset(flatten([for pattern in var.files : tolist(fileset(var.root, pattern))]))

  hash = substr(sha256(jsonencode({
    settings = var.settings
    files    = { for file in local.files : file => filesha256("${var.root}/${file}") }
  })), 0, 16)
}
