mock_provider "upcloud" {}

variables {
  server_id = "00000000-0000-4000-8000-000000000001"
}

run "only_default_rules" {
  command = plan

  assert {
    condition     = [for rule in upcloud_firewall_rules.this.firewall_rule : "${rule.direction} ${rule.action}"] == ["in drop", "out accept"]
    error_message = "Without rules, incoming traffic must be dropped and outgoing accepted"
  }

  assert {
    condition = alltrue([
      for rule in upcloud_firewall_rules.this.firewall_rule : alltrue([
        for name, value in rule : value == "" if !contains(["action", "direction", "family", "comment"], name)
      ])
    ])
    error_message = "A default rule with a protocol, address or port would leave a gap"
  }

  assert {
    condition     = upcloud_firewall_rules.this.server_id == var.server_id
    error_message = "The rules must belong to the server"
  }
}

run "one_rule_per_cidr_in_order" {
  command = plan

  variables {
    rules = [
      { direction = "in", protocol = "tcp", port = "443", source_ips = ["0.0.0.0/0", "::/0"], description = "HTTPS" },
      { direction = "in", protocol = "udp", port = "80-90", source_ips = ["192.0.2.0/25", "2001:DB8::/32"] },
      { direction = "in", protocol = "tcp", port = "any", source_ips = ["198.51.100.7/32", "2001:db8::7/128"] },
      { direction = "in", protocol = "icmp", source_ips = ["10.0.0.0/8"] },
      { direction = "in", protocol = "udp", port = "1024-65535", source_port = "53", source_ips = ["192.0.2.53/32"] },
      { direction = "in", protocol = "udp", port = "any", source_port = "100-200", source_ips = ["192.0.2.53/32"] },
    ]
  }

  assert {
    condition = [
      for rule in slice(upcloud_firewall_rules.this.firewall_rule, 0, 9) : join(" ", [
        rule.action, rule.direction, rule.family, rule.protocol,
        "${rule.source_address_start}-${rule.source_address_end}",
        "${rule.source_port_start}-${rule.source_port_end}",
        "${rule.destination_port_start}-${rule.destination_port_end}",
      ])
      ] == [
      "accept in IPv4 tcp - - 443-443",
      "accept in IPv6 tcp - - 443-443",
      "accept in IPv4 udp 192.0.2.0-192.0.2.127 - 80-90",
      "accept in IPv6 udp 2001:db8::-2001:db8:ffff:ffff:ffff:ffff:ffff:ffff - 80-90",
      "accept in IPv4 tcp 198.51.100.7-198.51.100.7 - -",
      "accept in IPv6 tcp 2001:db8::7-2001:db8::7 - -",
      "accept in IPv4 icmp 10.0.0.0-10.255.255.255 - -",
      "accept in IPv4 udp 192.0.2.53-192.0.2.53 53-53 1024-65535",
      "accept in IPv4 udp 192.0.2.53-192.0.2.53 100-200 -",
    ]
    error_message = "Wrong conversion: ${jsonencode(upcloud_firewall_rules.this.firewall_rule)}"
  }

  assert {
    condition     = alltrue([for rule in slice(upcloud_firewall_rules.this.firewall_rule, 0, 9) : rule.destination_address_start == "" && rule.destination_address_end == ""])
    error_message = "Incoming rules must not limit the destination"
  }

  assert {
    condition     = alltrue([for i in [0, 1] : upcloud_firewall_rules.this.firewall_rule[i].comment == "HTTPS"])
    error_message = "Every rule must keep the description"
  }

  assert {
    condition     = [for rule in slice(upcloud_firewall_rules.this.firewall_rule, 9, 11) : "${rule.direction} ${rule.action}"] == ["in drop", "out accept"] && length(upcloud_firewall_rules.this.firewall_rule) == 11
    error_message = "The default rules must be the last ones"
  }
}

run "outgoing_rules" {
  command = plan

  variables {
    default_outgoing_action = "drop"
    rules = [
      { direction = "out", protocol = "tcp", port = "443", destination_ips = ["192.0.2.0/24"] },
    ]
  }

  assert {
    condition = (
      upcloud_firewall_rules.this.firewall_rule[0].direction == "out" &&
      upcloud_firewall_rules.this.firewall_rule[0].destination_address_start == "192.0.2.0" &&
      upcloud_firewall_rules.this.firewall_rule[0].destination_address_end == "192.0.2.255" &&
      upcloud_firewall_rules.this.firewall_rule[0].source_address_start == "" &&
      upcloud_firewall_rules.this.firewall_rule[0].source_address_end == ""
    )
    error_message = "Outgoing rules must limit the destination"
  }

  assert {
    condition     = [for rule in slice(upcloud_firewall_rules.this.firewall_rule, 1, 3) : "${rule.direction} ${rule.action}"] == ["in drop", "out drop"]
    error_message = "Outgoing traffic without a rule must be dropped"
  }
}

run "most_rules" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22", source_ips = [for i in range(998) : cidrsubnet("10.0.0.0/8", 24, i)] }]
  }

  assert {
    condition     = length(upcloud_firewall_rules.this.firewall_rule) == 1000
    error_message = "998 rules and the 2 default rules must be possible"
  }
}

run "too_many_rules" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22", source_ips = [for i in range(999) : cidrsubnet("10.0.0.0/8", 24, i)] }]
  }

  expect_failures = [var.rules]
}

# An unknown direction counts as outgoing in the other checks, so only the direction is wrong here
run "unknown_direction" {
  command = plan

  variables {
    rules = [{ direction = "IN", protocol = "tcp", port = "22", destination_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "unknown_protocol" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "gre", port = "any", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "no_addresses" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22" }]
  }

  expect_failures = [var.rules]
}

run "addresses_of_the_other_direction" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22", source_ips = ["192.0.2.0/24"], destination_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "outgoing_rule_with_source" {
  command = plan

  variables {
    rules = [{ direction = "out", protocol = "tcp", port = "22", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "address_without_prefix" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22", source_ips = ["192.0.2.7"] }]
  }

  expect_failures = [var.rules]
}

run "host_bits_ipv4" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22", source_ips = ["192.0.2.7/24"] }]
  }

  expect_failures = [var.rules]
}

run "host_bits_ipv6" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22", source_ips = ["2001:db8::7/64"] }]
  }

  expect_failures = [var.rules]
}

run "ipv4_mapped_start" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22", source_ips = ["::ffff:192.0.2.7/128"] }]
  }

  expect_failures = [var.rules]
}

run "ipv4_mapped_end" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "22", source_ips = ["::/80"] }]
  }

  expect_failures = [var.rules]
}

run "tcp_without_port" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "port_zero" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "0", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "port_too_high" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "80-65536", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "port_range_backwards" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "90-80", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "port_list" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "tcp", port = "80,443", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "icmp_with_port" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "icmp", port = "any", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "invalid_source_port" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "udp", port = "any", source_port = "0", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "icmp_with_source_port" {
  command = plan

  variables {
    rules = [{ direction = "in", protocol = "icmp", source_port = "any", source_ips = ["192.0.2.0/24"] }]
  }

  expect_failures = [var.rules]
}

run "outgoing_rule_without_effect" {
  command = plan

  variables {
    rules = [{ direction = "out", protocol = "tcp", port = "443", destination_ips = ["0.0.0.0/0"] }]
  }

  expect_failures = [var.default_outgoing_action]
}

run "unknown_default_action" {
  command = plan

  variables {
    default_outgoing_action = "reject"
  }

  expect_failures = [var.default_outgoing_action]
}
