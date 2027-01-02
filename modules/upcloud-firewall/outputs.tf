output "id" {
  description = "ID of the firewall rules, the same as the ID of the server"
  value       = upcloud_firewall_rules.this.id
}
