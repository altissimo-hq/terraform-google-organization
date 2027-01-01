variable "domain" {
  description = "Cloud Identity or Google Workspace domain name for the organization (e.g. example.com)."
  type        = string
}

variable "iam_policy" {
  description = <<-EOT
    Authoritative IAM policy for the organization: a map of role to list of
    members. When set (even to `{}`), it replaces every binding on the
    organization—list every admin, group, domain, and service agent to keep.
    `null` (the default) leaves the organization's authoritative IAM policy
    unmanaged. Mutually exclusive with `iam_members`. Member strings support
    `DOMAIN` and `ORG_ID` placeholders.
  EOT
  type        = map(list(string))
  default     = null
}

variable "iam_members" {
  description = <<-EOT
    Additive IAM bindings for the organization: a map of role to list of
    members. Ensures each role/member pair is present without removing other
    bindings on the organization. Mutually exclusive with `iam_policy`. Member
    strings support `DOMAIN` and `ORG_ID` placeholders.
  EOT
  type        = map(list(string))
  default     = {}
}

variable "audit_configs" {
  description = <<-EOT
    Cloud Audit Logs configurations for the organization (e.g.
    `[{ service = "allServices", log_types = ["ADMIN_READ", "DATA_READ", "DATA_WRITE"] }]`).
    Defaults to `[]` (no audit log configuration managed). When `iam_policy` is
    set, these are embedded in the authoritative IAM policy; when `iam_policy`
    is `null`, standalone `google_organization_iam_audit_config` resources are
    created. `exempted_members` supports `DOMAIN` and `ORG_ID` placeholders.
  EOT
  type = list(object({
    service          = string
    log_types        = list(string)
    exempted_members = optional(list(string), [])
  }))
  default = []

  validation {
    condition = alltrue([
      for cfg in var.audit_configs : alltrue([
        for lt in cfg.log_types : contains(["ADMIN_READ", "DATA_READ", "DATA_WRITE"], lt)
      ])
    ])
    error_message = "Each audit_configs[].log_types entry must be one of ADMIN_READ, DATA_READ, or DATA_WRITE."
  }
}

variable "folder_deletion_protection" {
  description = "Default deletion_protection value for folders and subfolders (defaults to true, matching the Google provider)."
  type        = bool
  default     = true
}

variable "folders" {
  description = <<-EOT
    Top-level folders directly under the organization, keyed by folder name,
    with optional nested `children` (second-level folders) and per-folder IAM.
    `display_name` defaults to the map key. `iam_policy` is authoritative when
    non-null (even `{}`) and unmanaged when `null` (default); `iam_members` is
    additive and mutually exclusive with `iam_policy`. Member strings support
    `DOMAIN` and `ORG_ID` placeholders.
  EOT
  type = map(object({
    display_name        = optional(string)
    deletion_protection = optional(bool)
    iam_policy          = optional(map(list(string)))
    iam_members         = optional(map(list(string)), {})
    children = optional(map(object({
      display_name        = optional(string)
      deletion_protection = optional(bool)
      iam_policy          = optional(map(list(string)))
      iam_members         = optional(map(list(string)), {})
    })), {})
  }))
  default = {}
}

variable "org_policies" {
  description = <<-EOT
    Organization policies (Org Policy v2 API), keyed by constraint name without
    the `constraints/` prefix (for example `compute.requireOsLogin` or
    `iam.allowedPolicyMemberDomains`). Use shorthand fields (`enforce`,
    `allow_all`, `deny_all`, `allowed_values`, `denied_values`) for a single
    unconditional rule, `rules` for multiple or conditional rules, or `reset` to
    reset the policy. Per-project and per-folder exceptions can be set under
    `overrides`, keyed by `projects/<id>`, `folders/<id>`, or `folder:<key>`
    (referencing a folder or `Parent/Child` subfolder created by this module).
    List values support `DOMAIN`, `ORG_ID`, and `CUSTOMER_ID` placeholders.
  EOT
  type = map(object({
    enforce        = optional(bool)
    allow_all      = optional(bool)
    deny_all       = optional(bool)
    allowed_values = optional(list(string))
    denied_values  = optional(list(string))
    reset          = optional(bool)
    rules = optional(list(object({
      enforce        = optional(bool)
      allow_all      = optional(bool)
      deny_all       = optional(bool)
      allowed_values = optional(list(string))
      denied_values  = optional(list(string))
      condition = optional(object({
        expression  = string
        title       = optional(string)
        description = optional(string)
        location    = optional(string)
      }))
    })))
    overrides = optional(map(object({
      enforce             = optional(bool)
      allow_all           = optional(bool)
      deny_all            = optional(bool)
      allowed_values      = optional(list(string))
      denied_values       = optional(list(string))
      inherit_from_parent = optional(bool)
      reset               = optional(bool)
      rules = optional(list(object({
        enforce        = optional(bool)
        allow_all      = optional(bool)
        deny_all       = optional(bool)
        allowed_values = optional(list(string))
        denied_values  = optional(list(string))
        condition = optional(object({
          expression  = string
          title       = optional(string)
          description = optional(string)
          location    = optional(string)
        }))
      })))
    })), {})
  }))
  default = {}

  validation {
    condition = alltrue([
      for k in keys(var.org_policies) : !startswith(k, "constraints/")
    ])
    error_message = "Keys in org_policies must omit the 'constraints/' prefix (e.g. 'compute.requireOsLogin')."
  }

  validation {
    condition = alltrue(flatten([
      for _, policy in var.org_policies : [
        for target in keys(policy.overrides) :
        startswith(target, "projects/") || startswith(target, "folders/") || startswith(target, "folder:")
      ]
    ]))
    error_message = "Keys in org_policies[*].overrides must start with 'projects/', 'folders/', or 'folder:'."
  }

  validation {
    condition = alltrue([
      for _, policy in var.org_policies :
      policy.rules == null || (
        policy.enforce == null &&
        policy.allow_all == null &&
        policy.deny_all == null &&
        policy.allowed_values == null &&
        policy.denied_values == null
      )
    ])
    error_message = "In org_policies, do not combine 'rules' with shorthand fields (enforce, allow_all, deny_all, allowed_values, denied_values)."
  }

  validation {
    condition = alltrue(flatten([
      for _, policy in var.org_policies : [
        for _, override in policy.overrides :
        override.rules == null || (
          override.enforce == null &&
          override.allow_all == null &&
          override.deny_all == null &&
          override.allowed_values == null &&
          override.denied_values == null
        )
      ]
    ]))
    error_message = "In org_policies[*].overrides, do not combine 'rules' with shorthand fields (enforce, allow_all, deny_all, allowed_values, denied_values)."
  }
}

variable "essential_contacts" {
  description = <<-EOT
    Organization-level Essential Contacts, keyed by email address (`DOMAIN` is
    replaced with `var.domain`). Defaults to `language_tag = "en-US"` and
    `notification_category_subscriptions = ["ALL"]`.
  EOT
  type = map(object({
    language_tag                        = optional(string, "en-US")
    notification_category_subscriptions = optional(list(string), ["ALL"])
  }))
  default = {}
}

variable "session_control_bindings" {
  description = <<-EOT
    Cloud Session Control bindings (`google_access_context_manager_gcp_user_access_binding`),
    keyed by Cloud Identity group email (`DOMAIN` is replaced with `var.domain`).
    Passing `{}` for a group exempts its members from reauthentication
    (`session_length = "0s"`, `session_length_enabled = false`) for both
    `"Google Cloud SDK"` and `"Cloud Console"`.
  EOT
  type = map(object({
    applications           = optional(list(string), ["Google Cloud SDK", "Cloud Console"])
    session_length         = optional(string, "0s")
    session_length_enabled = optional(bool, false)
    session_reauth_method  = optional(string, "LOGIN")
    use_oidc_max_age       = optional(bool, false)
  }))
  default = {}
}

variable "tags" {
  description = <<-EOT
    Organization-level Resource Manager tag keys and values, keyed by tag key
    `short_name`. Each nested `values` map is keyed by value name (using
    `short_name` if provided, otherwise the map key).
  EOT
  type = map(object({
    description  = optional(string)
    purpose      = optional(string)
    purpose_data = optional(map(string))
    values = optional(map(object({
      short_name  = optional(string)
      description = optional(string)
    })), {})
  }))
  default = {}
}

variable "log_sinks" {
  description = <<-EOT
    Organization-level Cloud Logging sinks, keyed by sink name.
    `include_children` defaults to `true`.
  EOT
  type = map(object({
    destination      = string
    description      = optional(string)
    filter           = optional(string)
    include_children = optional(bool, true)
    disabled         = optional(bool, false)
    exclusions = optional(list(object({
      name        = string
      filter      = string
      description = optional(string)
      disabled    = optional(bool, false)
    })), [])
  }))
  default = {}
}

variable "metadata_export" {
  description = <<-EOT
    Optional configuration to export organization metadata (`organization_id`,
    `directory_customer_id`, `domain`, `folders`, `tags`, merged with
    `extra_data`) as a JSON object in a GCS bucket for downstream Terraform
    configs. `null` (the default) disables the export.
  EOT
  type = object({
    bucket      = string
    object_name = optional(string, "org.json")
    extra_data  = optional(map(any), {})
  })
  default = null
}
