variable "allowed_contact_domains" {
  description = <<-EOT
    Domain suffixes allowed by `essentialcontacts.allowedContactDomains` in
    `org_policies_baseline` (for example `["@DOMAIN", "@partner.example"]`).
    Pass `[]` to omit `essentialcontacts.allowedContactDomains` from the baseline.
  EOT
  type        = list(string)
  default     = ["@DOMAIN"]
}

variable "allowed_policy_member_domains" {
  description = <<-EOT
    Customer ID values allowed by `iam.allowedPolicyMemberDomains` in
    `org_policies_baseline` (for example `["is:CUSTOMER_ID"]`). Empty by default,
    which omits `iam.allowedPolicyMemberDomains` so public Cloud Run / GCS or
    external collaborators are not blocked unexpectedly.
  EOT
  type        = list(string)
  default     = []
}

variable "exclude_org_policies" {
  description = "Constraint names (without the `constraints/` prefix) to omit from `org_policies_baseline`, `org_policies_baseline_dry_run`, `org_policies_strict`, and `org_policies_strict_dry_run`."
  type        = list(string)
  default     = []
}

variable "org_policy_overrides" {
  description = <<-EOT
    Per-project or per-folder overrides to attach to matching policies in
    `org_policies_baseline` and `org_policies_strict`, keyed by constraint name
    and then by override target (`projects/<id>`, `folders/<id>`, or
    `folder:<key>`).
  EOT
  type = map(map(object({
    enforce             = optional(bool)
    allow_all           = optional(bool)
    deny_all            = optional(bool)
    allowed_values      = optional(list(string))
    denied_values       = optional(list(string))
    parameters          = optional(string)
    inherit_from_parent = optional(bool)
    reset               = optional(bool)
    rules = optional(list(object({
      enforce        = optional(bool)
      allow_all      = optional(bool)
      deny_all       = optional(bool)
      allowed_values = optional(list(string))
      denied_values  = optional(list(string))
      parameters     = optional(string)
      condition = optional(object({
        expression  = string
        title       = optional(string)
        description = optional(string)
        location    = optional(string)
      }))
    })))
    dry_run = optional(object({
      enforce             = optional(bool)
      allow_all           = optional(bool)
      deny_all            = optional(bool)
      allowed_values      = optional(list(string))
      denied_values       = optional(list(string))
      parameters          = optional(string)
      inherit_from_parent = optional(bool)
      reset               = optional(bool)
      rules = optional(list(object({
        enforce        = optional(bool)
        allow_all      = optional(bool)
        deny_all       = optional(bool)
        allowed_values = optional(list(string))
        denied_values  = optional(list(string))
        parameters     = optional(string)
        condition = optional(object({
          expression  = string
          title       = optional(string)
          description = optional(string)
          location    = optional(string)
        }))
      })))
    }))
  })))
  default = {}
}

variable "extra_iam_policy" {
  description = <<-EOT
    Additional organization-level IAM bindings (`role => [members]`) to
    union-merge and deduplicate per role into `iam_policy_gcp_groups`. Use this
    instead of HCL `merge()` so shared roles (such as
    `roles/resourcemanager.organizationAdmin`) combine members rather than
    overwriting each other.
  EOT
  type        = map(list(string))
  default     = {}
}

variable "exclude_gcp_groups" {
  description = "Standard `gcp-*` group short names (before `@DOMAIN`) to omit from `iam_policy_gcp_groups` (for example `[\"gcp-logging-admins\", \"gcp-monitoring-admins\"]`)."
  type        = list(string)
  default     = []
}

variable "include_domain_project_creator" {
  description = "When `true` (default), `iam_policy_gcp_groups` grants `domain:DOMAIN` both `roles/billing.creator` and `roles/resourcemanager.projectCreator`."
  type        = bool
  default     = true
}

variable "environment_tag_values" {
  description = "Tag values nested under the `environment` key in `tags_environment`."
  type = map(object({
    short_name  = optional(string)
    description = optional(string)
  }))
  default = {
    development = {
      description = "Development environment."
    }
    staging = {
      description = "Staging environment."
    }
    production = {
      description = "Production environment."
    }
  }
}
