# `upcloud-ephemeral-server` Module

Creates an [UpCloud](https://upcloud.com) server from a public or custom template, configured with cloud-init. Counterpart of [`hcloud-ephemeral-server`](../hcloud-ephemeral-server/).

- The metadata service is always on, because templates with cloud-init don't work without it.
- The firewall is on by default. Its rules come from [`upcloud-firewall`](../upcloud-firewall/). Without them, a new server drops all incoming traffic and accepts all outgoing traffic, [says UpCloud](https://upcloud.com/docs/products/networking/firewall/).
- No password is created or sent. Use `ssh_keys` or `user_data` for access.
- The server has one public IPv4 and one public IPv6 address.
- The disk belongs to the server and is deleted with it.

## Usage

```hcl
terraform {
  required_providers {
    upcloud = {
      source = "UpCloudLtd/upcloud"
    }
  }
}

provider "upcloud" {} # reads UPCLOUD_TOKEN

module "server" {
  source = "git::https://github.com/bumuellp/tofu-bum.git//modules/upcloud-ephemeral-server?ref=<version>"

  name      = "app-worker"
  plan      = "PREMIUM-2xCPU-4GB"
  zone      = "de-fra1"
  user_data = file("${path.module}/cloud-init.yaml")
  ssh_keys  = ["ssh-ed25519 AAAA... admin"]
}

module "firewall" {
  source = "git::https://github.com/bumuellp/tofu-bum.git//modules/upcloud-firewall?ref=<version>"

  server_id = module.server.id
  rules = [
    { direction = "in", protocol = "tcp", port = "22", source_ips = ["192.0.2.0/24"], description = "SSH" },
  ]
}
```

The firewall module also shows the rules that answers to DNS and NTP need.

## Inputs

| Name | Description | Default |
| :--- | :--- | :--- |
| `name` | Hostname and title of the server. | required |
| `plan` | Server plan (`upctl server plans`). | `"PREMIUM-1xCPU-1GB"` |
| `template` | UUID of a public or custom template, or the name of a public one (`upctl storage list --template`). | `"Ubuntu Server 24.04 LTS (Noble Numbat)"` |
| `zone` | Zone (`upctl zone list`). | `"de-fra1"` |
| `disk_size` | Size of the disk in GB (10 to 2048). `null` leaves it to UpCloud. | `null` |
| `disk_tier` | Storage tier of the disk, e.g. `maxiops`, `standard` or `hdd`. `null` leaves it to UpCloud. | `null` |
| `user_data` | cloud-init configuration or script, as plain text. | `""` |
| `firewall` | Whether the firewall is on. Without it, the rules of `upcloud-firewall` have no effect. | `true` |
| `ssh_keys` | Public SSH keys. The keys themselves, not IDs or names like at Hetzner. | `[]` |
| `labels` | Labels of the server. | `{}` |

## Outputs

| Name | Description |
| :--- | :--- |
| `id` | ID of the server, e.g. for `upcloud-firewall`. |
| `name` | Name of the server. |
| `ipv4_address` | Public IPv4 address. |
| `ipv6_address` | Public IPv6 address. |

## Good to know

- **Changes that replace the server**, and delete its disk: `user_data`, `ssh_keys`, `template`, `zone` and `disk_tier`. A new `plan` or `disk_size` only stops and starts it. The module doesn't grow the file system, cloud-init may do that at the next start.
- **Custom templates belong to one zone.** Packer can copy them to others with `clone_zones`. The copies have the same name, so use the UUID of the one in your zone.
- **Custom templates need cloud-init inside**, see [packer-plugin-upcloud#18](https://github.com/UpCloudLtd/packer-plugin-upcloud/issues/18).
- **`user_data` can't be compressed as a whole.** cloud-init decodes Base64 at Hetzner, but not at UpCloud (read in the code of cloud-init 25.1.4), so the module refuses the result of `base64gzip()`. Compressed `write_files` entries (`encoding: gz+b64`) work.
- **A `user_data` that is only a URL** is not the configuration itself. UpCloud loads the script from there.

## Not verified

The module was checked against version 5.53.0 of the provider, but not with a real account.

- The largest `user_data` that UpCloud accepts isn't documented, so the module doesn't check the size.
