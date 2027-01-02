mock_provider "upcloud" {}

variables {
  name = "app-worker"
}

run "safe_defaults" {
  command = plan

  assert {
    condition     = upcloud_server.this.firewall
    error_message = "The firewall must be on by default"
  }

  assert {
    condition     = upcloud_server.this.metadata
    error_message = "Templates with cloud-init need the metadata service"
  }

  assert {
    condition     = one(upcloud_server.this.login).password_delivery == "none" && !one(upcloud_server.this.login).create_password
    error_message = "No password may be created or sent"
  }
}

run "all_inputs" {
  command = plan

  variables {
    plan      = "PREMIUM-2xCPU-4GB"
    template  = "01000000-0000-4000-8000-000030240200"
    zone      = "fi-hel1"
    disk_size = 50
    disk_tier = "maxiops"
    user_data = "#cloud-config\n"
    ssh_keys  = ["ssh-ed25519 AAAA admin"]
    labels    = { env = "test" }
  }

  assert {
    condition = (
      upcloud_server.this.hostname == "app-worker" &&
      upcloud_server.this.title == "app-worker" &&
      upcloud_server.this.plan == "PREMIUM-2xCPU-4GB" &&
      upcloud_server.this.zone == "fi-hel1" &&
      upcloud_server.this.user_data == "#cloud-config\n" &&
      upcloud_server.this.labels == tomap({ env = "test" })
    )
    error_message = "The server must get the values of the inputs"
  }

  assert {
    condition = (
      upcloud_server.this.template[0].storage == "01000000-0000-4000-8000-000030240200" &&
      upcloud_server.this.template[0].size == 50 &&
      upcloud_server.this.template[0].tier == "maxiops"
    )
    error_message = "The disk must get the values of the inputs"
  }

  assert {
    condition     = one(upcloud_server.this.login).keys == tolist(["ssh-ed25519 AAAA admin"])
    error_message = "The server must get the SSH keys"
  }
}

run "outputs_match_the_address_family" {
  assert {
    condition = (
      upcloud_server.this.network_interface[0].ip_address_family == "IPv4" &&
      upcloud_server.this.network_interface[1].ip_address_family == "IPv6" &&
      output.ipv4_address == upcloud_server.this.network_interface[0].ip_address &&
      output.ipv6_address == upcloud_server.this.network_interface[1].ip_address
    )
    error_message = "ipv4_address and ipv6_address must come from the interface of their family"
  }

  assert {
    condition     = output.id == upcloud_server.this.id && output.name == "app-worker"
    error_message = "Wrong id or name"
  }
}

run "firewall_can_be_switched_off" {
  command = plan

  variables {
    firewall = false
  }

  assert {
    condition     = !upcloud_server.this.firewall
    error_message = "firewall = false must switch the firewall off"
  }
}

run "firewall_stays_on_with_null" {
  command = plan

  variables {
    firewall = null
  }

  assert {
    condition     = upcloud_server.this.firewall
    error_message = "null must not leave the decision to UpCloud"
  }
}

run "user_data_is_optional" {
  command = plan

  variables {
    user_data = null
  }
}

run "compressed_user_data" {
  command = plan

  variables {
    user_data = base64gzip("#cloud-config\n")
  }

  expect_failures = [var.user_data]
}

run "encoded_user_data" {
  command = plan

  variables {
    user_data = base64encode("#cloud-config\n")
  }

  expect_failures = [var.user_data]
}

run "user_data_script" {
  command = plan

  variables {
    user_data = "#!/bin/sh\necho hello\n"
  }
}

run "user_data_url" {
  command = plan

  variables {
    user_data = "https://example.com/setup"
  }
}

run "user_data_mime" {
  command = plan

  variables {
    user_data = "Content-Type: multipart/mixed; boundary=\"x\"\nMIME-Version: 1.0\n\n--x--\n"
  }
}

run "user_data_empty_line" {
  command = plan

  variables {
    user_data = "\n"
  }
}
