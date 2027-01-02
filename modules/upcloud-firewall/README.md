# `upcloud-firewall` Module

Firewall rules of one [UpCloud](https://upcloud.com) server. Takes the same `rules` as [`hcloud-firewall`](../hcloud-firewall/), plus an optional `source_port`, and converts them for UpCloud:

- Every CIDR becomes a rule of its own, with a start and end address and its address family.
- The last two rules are the defaults: other incoming traffic is dropped, other outgoing traffic is accepted or dropped (`default_outgoing_action`).
- Wrong values stop the plan, so that no rule gets lost or opens more than expected. But OpenTofu ignores misspelled field names, and without its `source_port` a rule allows more. So look at the plan.

The firewall has to be on at the server, which is the default of [`upcloud-ephemeral-server`](../upcloud-ephemeral-server/). It filters the public and utility network, but not private networks.

> [!IMPORTANT]
> **Answers to DNS, NTP and ping need incoming rules.** The firewall doesn't remember connections. Answers to outgoing TCP connections get through, but answers to outgoing UDP and ICMP don't, [says UpCloud](https://upcloud.com/docs/products/networking/firewall/). Without a rule for DNS, the server can't resolve names.

## Usage

```hcl
module "firewall" {
  source = "git::https://github.com/bumuellp/tofu-bum.git//modules/upcloud-firewall?ref=<version>"

  server_id = module.server.id

  rules = [
    { direction = "in", protocol = "tcp", port = "443", source_ips = ["0.0.0.0/0", "::/0"], description = "HTTPS" },

    # Answers come from the port of the service and arrive at a random high port
    {
      direction   = "in"
      protocol    = "udp"
      source_port = "53"
      port        = "1024-65535"
      source_ips  = ["94.237.127.9/32", "94.237.40.9/32", "2a04:3540:53::1/128", "2a04:3544:53::1/128"] # DNS servers of UpCloud, compare with the server
      description = "Answers to DNS"
    },
    {
      direction   = "in"
      protocol    = "udp"
      source_port = "123"
      port        = "1024-65535"
      source_ips  = ["192.0.2.123/32"] # the NTP server that is configured on the server
      description = "Answers to NTP"
    },

    # Also allows others to ping the server
    { direction = "in", protocol = "icmp", source_ips = ["0.0.0.0/0", "::/0"], description = "Ping and its answers" },
  ]
}
```

Some NTP clients send from port 123 instead of a high port. Their answers need `port = "123"`.

Always limit `source_ips` to the servers that are asked. A source port alone is no proof of who sent a packet: anyone can send from port 53.

To limit outgoing traffic, drop it by default and allow what is needed:

```hcl
  default_outgoing_action = "drop"

  rules = [
    { direction = "out", protocol = "udp", port = "53", destination_ips = ["94.237.127.9/32", "94.237.40.9/32", "2a04:3540:53::1/128", "2a04:3544:53::1/128"], description = "DNS" },
    { direction = "out", protocol = "tcp", port = "53", destination_ips = ["94.237.127.9/32", "94.237.40.9/32", "2a04:3540:53::1/128", "2a04:3544:53::1/128"], description = "DNS, for long answers" },
    { direction = "out", protocol = "tcp", port = "443", destination_ips = ["0.0.0.0/0", "::/0"], description = "HTTPS" },
    # ... and the incoming rules from above
  ]
```

## Wait for the rules

The rules are only added once the server has started. What the firewall does without rules isn't verified, UpCloud's documentation isn't clear about it. So be prepared for both:

- **The server may be open in both directions.** Until the rules arrive, and also while they are deleted or replaced, because the provider then sends an empty list first. Services on the server should be safe without the firewall for that time, and `default_outgoing_action = "drop"` doesn't limit anything yet.
- **Answers to DNS may be dropped**, while cloud-init is already running. Let it wait until names resolve, before it installs packages:

  ```yaml
  #cloud-config
  bootcmd:
    # At most 5 minutes. After that, cloud-init reports an error and carries on.
    - timeout 300 sh -c 'until getent hosts archive.ubuntu.com; do sleep 5; done'
  ```

  `bootcmd` runs before packages are installed, and at every start of the server. SSH only starts after it.

## Inputs

| Name | Description | Default |
| :--- | :--- | :--- |
| `server_id` | ID of the server that the rules belong to. | required |
| `rules` | Traffic to allow, see below. | `[]` |
| `default_outgoing_action` | What happens to outgoing traffic without a matching rule: `accept` or `drop`. | `"accept"` |

Each rule has these fields:

| Name | Description |
| :--- | :--- |
| `direction` | `in` or `out`. |
| `protocol` | `tcp`, `udp` or `icmp`. UpCloud doesn't know `gre` and `esp`. |
| `port` | Destination port for `tcp` and `udp`: `"80"`, `"80-90"` or `"any"`. Not allowed for `icmp`. |
| `source_port` | Optional source port for `tcp` and `udp`, in the same format. Without it, every port. `hcloud-firewall` doesn't have this field. |
| `source_ips` | CIDRs, for `in` only. Use `["0.0.0.0/0", "::/0"]` for every address. |
| `destination_ips` | CIDRs, for `out` only. |
| `description` | Optional, up to 250 characters. |

## Outputs

| Name | Description |
| :--- | :--- |
| `id` | ID of the rules, the same as the ID of the server. |

## Differences to `hcloud-firewall`

- **The rules belong to exactly one server.** Use the module once per server. It replaces all rules of the server, also those that were added elsewhere.
- **Outgoing rules need `default_outgoing_action = "drop"`.** Hetzner blocks other outgoing traffic as soon as there is one outgoing rule. Here they would have no effect with `accept`, so the module refuses that.
- **At most 1000 rules per server**, including the two default rules. Each CIDR counts as one.
- **The rules arrive after the server was created**, and are missing for a moment when they are replaced, see [above](#wait-for-the-rules).
- **The plan doesn't show every change made outside of OpenTofu.** With version 5.53.0 of the provider, it stays empty when all rules or only the last ones were deleted, or when a default rule got an address family. `tofu apply -replace=module.firewall.upcloud_firewall_rules.this` writes all rules again, but deletes them first.

## Not verified

The module was checked against version 5.53.0 of the provider, but not with a real account. Still open:

- Whether `icmp` with an IPv6 CIDR covers all of ICMPv6, and whether IPv6 works without such a rule. Allow `icmp` from `::/0` when the server uses IPv6.
- Whether answers to incoming TCP connections get through with `default_outgoing_action = "drop"`. UpCloud only describes answers to outgoing ones.
- Whether UpCloud returns IPv6 addresses in the same notation. If not, every plan shows a change.
- What the firewall does without rules: before they arrive, while they are replaced, and between their deletion and the deletion of the server. Expect that everything is open.
