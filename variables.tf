variable "base_ami" {
  description = "The base AMI for the instances. This module assumes a Debian-based AMI."
  type        = string
}

variable "instance_type" {
  description = "The instance type"
  type        = string
  default     = "t3.nano"
}

variable "availability_zone" {
  description = "The AWS region to deploy to"
  type        = string
}

variable "replicas" {
  description = "The number of gateway instances to deploy when using firezone_token (legacy). Defaults to 3. Must not be set when using firezone_tokens, where the number of instances is the length of the token list."
  type        = number
  default     = null
}

variable "firezone_token" {
  description = "A multi-owner Firezone token shared by all Gateway instances (legacy). New deployments should use firezone_tokens instead. Mutually exclusive with firezone_tokens."
  type        = string
  default     = null
  sensitive   = true
}

variable "firezone_tokens" {
  description = "A list of single-owner Firezone tokens, one per Gateway instance. Each token can only be used by one connected Gateway at a time. The number of Gateway instances deployed is the length of this list. Mutually exclusive with firezone_token."
  type        = list(string)
  default     = null
  sensitive   = true
}

variable "firezone_version" {
  description = "The Gateway version to install from the Firezone APT repository, or \"latest\". Changing it replaces the instances."
  type        = string
  default     = "latest"

  validation {
    condition     = var.firezone_version == "latest" || can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.firezone_version))
    error_message = "firezone_version must be \"latest\" or a version such as \"1.6.5\"."
  }
}

variable "firezone_apt_distribution" {
  description = "The Firezone APT repository distribution to install the Gateway from: \"stable\" for released versions, or \"preview\" for builds that are not released yet. Changing it replaces the instances."
  type        = string
  nullable    = false
  default     = "stable"

  validation {
    condition     = contains(["stable", "preview"], var.firezone_apt_distribution)
    error_message = "firezone_apt_distribution must be \"stable\" or \"preview\"."
  }
}

variable "firezone_api_url" {
  description = "The Firezone API URL"
  type        = string
  default     = "wss://api.firezone.dev"
}

variable "vpc" {
  description = "The VPC id to use"
  type        = string
}

variable "private_subnet" {
  description = "The private subnet id"
  type        = string
}

variable "attach_public_ips" {
  description = "Whether to attach public IPs to the instances"
  type        = bool
  default     = true
}

variable "instance_security_groups" {
  description = "The security group ids to attach to the instances"
  type        = list(string)
}

variable "extra_tags" {
  description = "Extra tags for the instances"
  type        = map(string)
  default     = {}
}

variable "aws_eip_ids" {
  description = "The Elasitc IP ids to attach to the instances. Must be the same length as replicas if provided."
  type        = list(string)
  default     = []
}

variable "log_level" {
  description = "Sets RUST_LOG environment variable which applications should use to configure Rust Logger. Default: 'info'."
  nullable    = false
  type        = string
  default     = "info"
}

variable "log_format" {
  description = "Sets FIREZONE_LOG_FORMAT environment variable which applications should use to configure Rust Logger format. Default: 'human'."
  nullable    = false
  type        = string
  default     = "human"

  validation {
    condition     = contains(["human", "json"], var.log_format)
    error_message = "log_format must be either 'human' or 'json'."
  }
}

variable "enable_flow_logs" {
  description = "Sets FIREZONE_FLOW_LOGS=true for the Gateway when enabled. Default: false."
  nullable    = false
  type        = bool
  default     = false
}

variable "swap_size_gb" {
  description = "Size of the swap file in GB, or 0 for no swap. Changing it replaces the instances."
  type        = number
  nullable    = false
  default     = 0

  validation {
    condition     = var.swap_size_gb >= 0 && floor(var.swap_size_gb) == var.swap_size_gb
    error_message = "swap_size_gb must be a whole number of 0 or more."
  }
}

variable "additional_startup_commands" {
  description = "Additional shell commands to run on each instance after the Gateway starts. Each list item is run in order. Changing it replaces the instances."
  type        = list(string)
  nullable    = false
  default     = []

  validation {
    condition     = alltrue([for command in var.additional_startup_commands : trimspace(command) != ""])
    error_message = "additional_startup_commands cannot contain empty commands."
  }
}

variable "auto_upgrade_schedule" {
  description = "When to upgrade the Gateway package from the Firezone APT repository in place, as a systemd OnCalendar expression such as \"minutely\", \"hourly\" or \"*-*-* 03:00:00\". Requires firezone_version = \"latest\". The Gateway is not upgraded in place when this is null. Changing it replaces the instances."
  type        = string
  default     = null

  validation {
    condition     = var.auto_upgrade_schedule == null ? true : can(regex("^[^\\n'\"]+$", var.auto_upgrade_schedule))
    error_message = "auto_upgrade_schedule must be a single-line systemd OnCalendar expression without quotes."
  }
}

variable "firezone_no_telemetry" {
  description = "Sets FIREZONE_NO_TELEMETRY=true, which turns off the Gateway's crash reporting."
  nullable    = false
  type        = bool
  default     = false
}

variable "rust_backtrace" {
  description = "Sets RUST_BACKTRACE for the Gateway process: \"0\", \"1\" or \"full\". Unset by default."
  type        = string
  default     = null

  validation {
    condition     = var.rust_backtrace == null ? true : contains(["0", "1", "full"], var.rust_backtrace)
    error_message = "rust_backtrace must be \"0\", \"1\" or \"full\"."
  }
}
