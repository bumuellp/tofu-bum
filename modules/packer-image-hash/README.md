# `packer-image-hash` Module

Calculates a hash that identifies what a machine image was built from. The build stores it in a label, and servers only start from an image with the current hash. An outdated image is then never used, and an old one can stay until its replacement exists.

The module needs no providers.

## Usage

Create a small folder that both the image build and the server start read, for example `golden-image/main.tf`. Keep it outside the folders in `root`: OpenTofu writes temporary files next to it, which would change the hash.

```hcl
module "image" {
  source = "git::https://github.com/bumuellp/tofu-bum.git//modules/packer-image-hash?ref=<version>"

  root  = "${path.module}/../packer"
  files = ["**", "../config/game-image.txt"] # everything that reaches the image

  # Names of the Packer variables that receive the values
  settings = {
    keyboard_layout = "de"
  }
}

output "hash" {
  value = module.image.hash
}
```

Build the image with exactly these values. Give the variables no default in Packer, so that a forgotten setting stops the build:

```bash
tofu -chdir=golden-image init -input=false
tofu -chdir=golden-image console <<<'jsonencode(module.image.packer_variables)' | jq -r . >image.pkrvars.json
packer build -var-file=image.pkrvars.json packer
```

In GitHub Actions, set `tofu_wrapper: false` for `opentofu/setup-opentofu`. Its wrapper doesn't pass on stdin, so `tofu console` would hang.

Find the image where the server is created:

```hcl
module "golden_image" {
  source = "../golden-image"
}

data "hcloud_images" "golden" {
  with_selector = "role=my-golden-image,config_hash=${module.golden_image.hash}"
  with_status   = ["available"]
  most_recent   = true
}
```

## Inputs

| Name | Description | Default |
| :--- | :--- | :--- |
| `root` | Folder that the patterns in `files` start from. | required |
| `files` | Patterns of all files that affect the image, relative to `root` ([`fileset`](https://opentofu.org/docs/language/functions/fileset/) syntax, `../` is allowed). A pattern without a match is an error. | `["**"]` |
| `settings` | Values that affect the image, with the names of the Packer variables that receive them. | `{}` |

## Outputs

| Name | Description |
| :--- | :--- |
| `hash` | 16 hex characters. Changes with every setting, file name and file content, but not with the location of `root`. |
| `packer_variables` | All `settings`, plus the hash as `config_hash`. |

Where and on which server type to build doesn't belong into `settings`, or a change there rebuilds the image.
