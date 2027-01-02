output "id" {
  description = "ID of the UpCloud server"
  value       = upcloud_server.this.id
}

output "name" {
  description = "Name of the UpCloud server"
  value       = upcloud_server.this.hostname
}

output "ipv4_address" {
  description = "Public IPv4 address of the server"
  value       = upcloud_server.this.network_interface[0].ip_address
}

output "ipv6_address" {
  description = "Public IPv6 address of the server"
  value       = upcloud_server.this.network_interface[1].ip_address
}
