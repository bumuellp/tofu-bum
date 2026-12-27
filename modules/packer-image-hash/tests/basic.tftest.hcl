variables {
  root = "./tests/fixtures/image"
}

# If this value changes, a release of the module makes every existing image outdated
run "hash_stays_the_same_between_releases" {
  command = plan

  variables {
    settings = { keyboard_layout = "de", container_images = ["game:1"] }
  }

  assert {
    condition     = output.hash == "6299d92ce6646d82"
    error_message = "The hash of the same content changed: ${output.hash}"
  }

  assert {
    condition     = output.packer_variables == merge(var.settings, { config_hash = output.hash })
    error_message = "Packer must get all settings and the hash"
  }
}

# The other runs compare their hash with this one
run "only_files" {
  command = plan

  assert {
    condition     = output.hash == "c107270363705830" && output.packer_variables == { config_hash = output.hash }
    error_message = "An image without settings needs a hash too"
  }
}

run "changed_setting" {
  command = plan

  variables {
    settings = { keyboard_layout = "us" }
  }

  assert {
    condition     = output.hash != "c107270363705830"
    error_message = "Settings must change the hash"
  }
}

run "changed_file" {
  command = plan

  variables {
    root = "./tests/fixtures/image-changed"
  }

  assert {
    condition     = output.hash != "c107270363705830"
    error_message = "The content of files in subfolders must change the hash"
  }
}

run "file_outside_root" {
  command = plan

  variables {
    files = ["**", "../game-image.txt"]
  }

  assert {
    condition     = output.hash != "c107270363705830"
    error_message = "Files outside root must change the hash"
  }
}

run "order_and_overlap_of_patterns" {
  command = plan

  variables {
    files = ["scripts/*", "template.txt", "**"]
  }

  assert {
    condition     = output.hash == "c107270363705830"
    error_message = "The same files must result in the same hash"
  }
}

run "pattern_without_match" {
  command = plan

  variables {
    files = ["**", "typo.txt"]
  }

  expect_failures = [var.files]
}

run "no_patterns" {
  command = plan

  variables {
    files = []
  }

  expect_failures = [var.files]
}

run "reserved_setting" {
  command = plan

  variables {
    settings = { config_hash = "x" }
  }

  expect_failures = [var.settings]
}
