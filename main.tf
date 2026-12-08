# Checked here, outside any count, so an empty token list can't skip them.
data "aws_region" "current" {
  lifecycle {
    precondition {
      condition     = (var.firezone_token != null) != (var.firezone_tokens != null)
      error_message = "Exactly one of firezone_token (multi-owner) or firezone_tokens (single-owner, one per instance) must be set."
    }

    precondition {
      condition     = var.firezone_tokens == null || var.replicas == null
      error_message = "replicas cannot be set when firezone_tokens is used; the number of instances is determined by the length of the token list."
    }

    precondition {
      condition     = var.auto_upgrade_schedule == null || var.firezone_version == "latest"
      error_message = "auto_upgrade_schedule keeps the Gateway on the newest version, so firezone_version must be \"latest\" when it is set."
    }
  }
}

locals {
  # In single-owner mode the instance count comes from the token list;
  # in legacy multi-owner mode it comes from var.replicas (default 3).
  replicas = var.firezone_tokens != null ? length(var.firezone_tokens) : coalesce(var.replicas, 3)
}

resource "aws_instance" "gateway" {
  availability_zone = var.availability_zone
  count             = local.replicas
  ami               = var.base_ami
  instance_type     = var.instance_type
  subnet_id         = var.private_subnet
  security_groups   = var.instance_security_groups

  # We will attach a public IP to the instances ourselves.
  # Intended to minimize IP churn.
  associate_public_ip_address = false

  # user_data only runs on first boot, so replace the instance when it changes.
  user_data_replace_on_change = true

  user_data = base64encode(templatefile("${path.module}/templates/user-data.sh", {
    firezone_package = var.firezone_version == "latest" ? "firezone-gateway" : "firezone-gateway=${var.firezone_version}"
    firezone_token   = var.firezone_tokens != null ? var.firezone_tokens[count.index] : var.firezone_token
    firezone_api_url = var.firezone_api_url
    log_format       = var.log_format
    log_level        = var.log_level
    enable_flow_logs = var.enable_flow_logs
    no_telemetry     = var.firezone_no_telemetry
    rust_backtrace   = var.rust_backtrace

    otel_resource_attributes = "cloud.provider=aws,cloud.region=${data.aws_region.current.region}"

    firezone_apt_distribution   = var.firezone_apt_distribution
    auto_upgrade_schedule       = var.auto_upgrade_schedule
    additional_startup_commands = var.additional_startup_commands
    swap_size_gb                = var.swap_size_gb
  }))

  tags = merge({
    Name = "firezone-gateway-instance"
  }, var.extra_tags)

  lifecycle {
    # The replacement retries until the old instance releases its token.
    create_before_destroy = true
  }
}

# Associate the Elastic IPs with the Gateway instances.
resource "aws_eip_association" "gateway" {
  count         = length(var.aws_eip_ids)
  instance_id   = aws_instance.gateway[count.index].id
  allocation_id = var.aws_eip_ids[count.index]

  lifecycle {
    precondition {
      condition     = length(var.aws_eip_ids) == 0 || length(var.aws_eip_ids) == local.replicas
      error_message = "The number of EIPs must match the number of Gateway instances."
    }
  }
}
