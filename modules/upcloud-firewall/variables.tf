variable "server_id" {
  description = "ID of the UpCloud server that the rules belong to"
  type        = string
}

variable "rules" {
  description = "List of firewall rule definitions. They allow traffic, everything else is up to the default rules"
  type = list(object({
    direction       = string
    protocol        = string
    port            = optional(string)
    source_port     = optional(string)
    source_ips      = optional(list(string), [])
    destination_ips = optional(list(string), [])
    description     = optional(string, "")
  }))
  default  = []
  nullable = false

  validation {
    condition     = alltrue([for rule in var.rules : try(contains(["in", "out"], rule.direction), false)])
    error_message = "The direction of a rule must be \"in\" or \"out\"."
  }

  validation {
    condition     = alltrue([for rule in var.rules : try(contains(["tcp", "udp", "icmp"], rule.protocol), false)])
    error_message = "The protocol of a rule must be \"tcp\", \"udp\" or \"icmp\". UpCloud knows no others."
  }

  # A rule without addresses would otherwise disappear
  validation {
    condition = alltrue([
      for rule in var.rules : rule.direction == "in" ?
      length(rule.source_ips) > 0 && length(rule.destination_ips) == 0 :
      length(rule.destination_ips) > 0 && length(rule.source_ips) == 0
    ])
    error_message = "Rules with direction \"in\" need source_ips and no destination_ips, and the other way round for \"out\". Use [\"0.0.0.0/0\", \"::/0\"] for every address."
  }

  # cidrhost() ignores host bits, so 192.0.2.7/24 would open more than its author may have meant.
  # The message names the first wrong address, without revealing sensitive ones. It is also built when
  # all are right, and then needs the "-".
  validation {
    condition = alltrue([
      for cidr in flatten([for rule in var.rules : concat(rule.source_ips, rule.destination_ips)]) :
      try(cidrhost(cidr, 0) == cidrhost("${split("/", cidr)[0]}/${strcontains(cidr, ":") ? 128 : 32}", 0), false)
    ])
    error_message = "Every address must be a CIDR that starts at its first address, e.g. 192.0.2.0/24, 192.0.2.7/32 or 2001:db8::/32. Wrong: ${coalesce(concat([
      for cidr in flatten([for rule in var.rules : concat(rule.source_ips, rule.destination_ips)]) :
      nonsensitive(try(cidrhost(cidr, 0) == cidrhost("${split("/", cidr)[0]}/${strcontains(cidr, ":") ? 128 : 32}", 0), false)) ?
      null : nonsensitive(issensitive(cidr) ? "a sensitive value" : jsonencode(cidr))
    ], ["-"])...)}"
  }

  # cidrhost() returns these as IPv4 addresses, which don't fit to the family of the rule
  validation {
    condition = alltrue([
      for cidr in flatten([for rule in var.rules : concat(rule.source_ips, rule.destination_ips)]) :
      try(strcontains(cidrhost(cidr, 0), ":") && strcontains(cidrhost(cidr, -1), ":"), true)
      if try(strcontains(cidr, ":"), false)
    ])
    error_message = "IPv6 ranges must not start or end with an IPv4-mapped address (::ffff:0:0/96). Use the IPv4 CIDR instead."
  }

  validation {
    condition = alltrue([
      for port in flatten([
        for rule in var.rules : [rule.port, rule.source_port == null ? "any" : rule.source_port] if rule.protocol != "icmp"
      ]) :
      port == "any" || try(
        can(regex("^[1-9][0-9]*(-[1-9][0-9]*)?$", port)) &&
        tonumber(split("-", port)[0]) <= tonumber(reverse(split("-", port))[0]) &&
        tonumber(reverse(split("-", port))[0]) <= 65535,
        false
      )
    ])
    error_message = "Rules for tcp and udp need a port, and may have a source_port: a number from 1 to 65535 (\"80\"), a range (\"80-90\"), or \"any\"."
  }

  validation {
    condition     = alltrue([for rule in var.rules : rule.port == null && rule.source_port == null if rule.protocol == "icmp"])
    error_message = "Rules for icmp must not have a port or source_port."
  }

  validation {
    condition     = length(flatten([for rule in var.rules : concat(rule.source_ips, rule.destination_ips)])) + 2 <= 1000
    error_message = "UpCloud allows 1000 rules per server. Each CIDR of a rule counts as one, and the module adds 2 default rules."
  }
}

variable "default_outgoing_action" {
  description = "What happens to outgoing traffic without a matching rule: accept or drop"
  type        = string
  default     = "accept"
  nullable    = false

  validation {
    condition     = contains(["accept", "drop"], var.default_outgoing_action)
    error_message = "default_outgoing_action must be \"accept\" or \"drop\"."
  }

  # All rules allow traffic, so they would look like a restriction without being one
  validation {
    condition     = var.default_outgoing_action == "drop" || alltrue([for rule in var.rules : rule.direction != "out"])
    error_message = "Rules with direction \"out\" have no effect while all outgoing traffic is accepted. Set default_outgoing_action to \"drop\", or remove them."
  }
}
