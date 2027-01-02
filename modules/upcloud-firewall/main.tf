locals {
  # UpCloud rules have only one address range, so each CIDR becomes a rule of its own
  allow_rules = flatten([
    for rule in var.rules : [
      for cidr in concat(rule.source_ips, rule.destination_ips) : {
        action      = "accept"
        direction   = rule.direction
        protocol    = rule.protocol
        description = rule.description
        family      = strcontains(cidr, ":") ? "IPv6" : "IPv4"

        # Empty means every address of the family, or every port
        address_start = endswith(cidr, "/0") ? "" : cidrhost(cidr, 0)
        address_end   = endswith(cidr, "/0") ? "" : cidrhost(cidr, -1)
        port_start    = rule.port == null || rule.port == "any" ? "" : split("-", rule.port)[0]
        port_end      = rule.port == null || rule.port == "any" ? "" : reverse(split("-", rule.port))[0]
      }
    ]
  ])

  default_actions = {
    in  = "drop"
    out = var.default_outgoing_action
  }

  default_rules = [
    for direction, action in local.default_actions : {
      action        = action
      direction     = direction
      protocol      = ""
      description   = "Default"
      family        = null # the provider doesn't accept an empty one
      address_start = ""
      address_end   = ""
      port_start    = ""
      port_end      = ""
    }
  ]
}

resource "upcloud_firewall_rules" "this" {
  server_id = var.server_id

  dynamic "firewall_rule" {
    # The first matching rule decides, so the default rules have to be the last ones
    for_each = concat(local.allow_rules, local.default_rules)

    # Fields that are missing here could be changed outside of OpenTofu without showing up in the plan,
    # so unused ones are empty. The family of the default rules can't be, and deleted rules at the end
    # of the list don't show up either.
    content {
      action                    = firewall_rule.value.action
      direction                 = firewall_rule.value.direction
      family                    = firewall_rule.value.family
      protocol                  = firewall_rule.value.protocol
      icmp_type                 = ""
      source_address_start      = firewall_rule.value.direction == "in" ? firewall_rule.value.address_start : ""
      source_address_end        = firewall_rule.value.direction == "in" ? firewall_rule.value.address_end : ""
      source_port_start         = ""
      source_port_end           = ""
      destination_address_start = firewall_rule.value.direction == "out" ? firewall_rule.value.address_start : ""
      destination_address_end   = firewall_rule.value.direction == "out" ? firewall_rule.value.address_end : ""
      destination_port_start    = firewall_rule.value.port_start
      destination_port_end      = firewall_rule.value.port_end
      comment                   = firewall_rule.value.description
    }
  }
}
