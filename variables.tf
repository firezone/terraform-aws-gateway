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
