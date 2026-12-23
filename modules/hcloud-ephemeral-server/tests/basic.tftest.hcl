mock_provider "hcloud" {}

variables {
  name = "app-worker"
}

run "user_data_at_the_limit" {
  command = plan

  variables {
    user_data = join("", [for i in range(32) : format("%01024d", i)])
  }
}

run "user_data_above_the_limit" {
  command = plan

  variables {
    user_data = "${join("", [for i in range(32) : format("%01024d", i)])}x"
  }

  expect_failures = [var.user_data]
}

# 16384 characters, but 3 bytes each
run "user_data_size_counts_bytes" {
  command = plan

  variables {
    user_data = replace(join("", [for i in range(16) : format("%01024d", 0)]), "0", "€")
  }

  expect_failures = [var.user_data]
}

run "user_data_is_optional" {
  command = plan

  variables {
    user_data = null
  }
}
