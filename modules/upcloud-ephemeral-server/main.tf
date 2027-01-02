resource "upcloud_server" "this" {
  hostname  = var.name
  title     = var.name
  plan      = var.plan
  zone      = var.zone
  firewall  = var.firewall
  user_data = var.user_data
  labels    = var.labels

  # Templates with cloud-init can't be used without the metadata service
  metadata = true

  template {
    storage = var.template
    size    = var.disk_size
    tier    = var.disk_tier
  }

  login {
    keys              = var.ssh_keys
    password_delivery = "none"
  }

  # The outputs depend on this order
  network_interface {
    type              = "public"
    ip_address_family = "IPv4"
  }

  network_interface {
    type              = "public"
    ip_address_family = "IPv6"
  }
}
