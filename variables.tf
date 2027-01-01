variable "domain" {
  description = "Cloud Identity or Google Workspace domain name for the organization (e.g. example.com). Exactly one of `domain` or `org_id` must be specified."
  type        = string
  default     = null
}

variable "org_id" {
  description = "Numeric Google Cloud organization ID (e.g. \"123456789012\"). Alternative to `domain` lookup; useful when the caller lacks org search permission or the org has multiple domains. Exactly one of `domain` or `org_id` must be specified."
  type        = string
  default     = null

  validation {
    condition     = var.org_id == null || can(regex("^[0-9]+$", var.org_id))
    error_message = "org_id must be a numeric organization ID without the 'organizations/' prefix."
  }
}

variable "iam_policy" {
  description = <<-EOT
    Authoritative IAM policy for the organization: a map of role to list of
    members. When set, it replaces every binding **and every audit log config**
    on the organization—list every admin, group, domain, and org service agent
    to keep, and pass `audit_configs` for any audit logs to keep.
    `null` (the default) leaves the policy unmanaged if it was never managed by
    this module. **Warning:** changing an already-applied `iam_policy` back to
    `null` destroys `google_organization_iam_policy` and wipes live org IAM—run
    `terraform state rm` first to stop managing it safely. Mutually exclusive
    with `iam_members`. Member strings replace literal `DOMAIN` and `ORG_ID`
    substrings.
  EOT
  type        = map(list(string))
  default     = null
}

variable "allow_empty_org_admin" {
  description = "Allow authoritative `iam_policy` without any member in `roles/resourcemanager.organizationAdmin`. Defaults to `false` as a lockout guard."
  type        = bool
  default     = false
}

variable "iam_members" {
  description = <<-EOT
    Additive IAM bindings for the organization: a map of role to list of
    members. Ensures each role/member pair is present without removing other
    bindings on the organization. Mutually exclusive with `iam_policy`. Member
    strings must be known at plan time and replace literal `DOMAIN` and `ORG_ID`
    substrings.
  EOT
  type        = map(list(string))
  default     = {}
}

variable "audit_configs" {
  description = <<-EOT
    Cloud Audit Logs configurations for the organization (e.g.
    `[{ service = "allServices", log_types = ["ADMIN_READ", "DATA_READ", "DATA_WRITE"] }]`).
    When `iam_policy` is `null`, `[]` leaves org audit configs unmanaged and
    non-empty entries create standalone `google_organization_iam_audit_config`
    resources. **When `iam_policy` is set**, `audit_configs` is embedded in the
    authoritative org IAM policy, so `[]` **removes any existing org audit
    configs** (including ones configured in the console). `exempted_members`
    replaces literal `DOMAIN` and `ORG_ID` substrings.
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
    with optional nested `children` (second-level folders), per-folder IAM, and
    Resource Manager `tag_bindings`. `display_name` defaults to the map key.
    `iam_policy` is authoritative when non-null (even `{}`) and unmanaged when
    `null` (if never set; run `terraform state rm` before changing a managed
    `iam_policy` back to `null`). `iam_members` is additive and mutually
    exclusive with `iam_policy`. `tag_bindings` accepts either `tagValues/<id>`
    or `tag:<key>/<value>` referencing a tag value defined in `var.tags`.
    Member strings replace literal `DOMAIN` and `ORG_ID` substrings.
  EOT
  type = map(object({
    display_name        = optional(string)
    deletion_protection = optional(bool)
    iam_policy          = optional(map(list(string)))
    iam_members         = optional(map(list(string)), {})
    tag_bindings        = optional(list(string), [])
    children = optional(map(object({
      display_name        = optional(string)
      deletion_protection = optional(bool)
      iam_policy          = optional(map(list(string)))
      iam_members         = optional(map(list(string)), {})
      tag_bindings        = optional(list(string), [])
    })), {})
  }))
  default = {}

  validation {
    condition = alltrue(flatten([
      for _, f in var.folders : concat(
        [for tv in f.tag_bindings : startswith(tv, "tagValues/") || startswith(tv, "tag:")],
        flatten([
          for _, c in f.children : [
            for tv in c.tag_bindings : startswith(tv, "tagValues/") || startswith(tv, "tag:")
          ]
        ])
      )
    ]))
    error_message = "Each folder/subfolder tag_bindings entry must start with 'tagValues/' or 'tag:'."
  }
}

variable "org_policies" {
  description = <<-EOT
    Organization policies (Org Policy v2 API), keyed by constraint name without
    the `constraints/` prefix (for example `compute.requireOsLogin` or
    `iam.allowedPolicyMemberDomains`). Use shorthand fields (`enforce`,
    `allow_all`, `deny_all`, `allowed_values`, `denied_values`, `parameters`)
    for a single unconditional rule, `rules` for multiple or conditional rules,
    `reset` to reset the policy, or `dry_run` to configure `dry_run_spec`
    (with or without a live `spec`). Per-project and per-folder exceptions can
    be set under `overrides`, keyed by `projects/<id>`, `folders/<id>`, or
    `folder:<key>` (referencing a folder or `Parent/Child` subfolder created by
    this module). List values replace literal `DOMAIN`, `ORG_ID`, and
    `CUSTOMER_ID` substrings.
  EOT
  type = map(object({
    enforce        = optional(bool)
    allow_all      = optional(bool)
    deny_all       = optional(bool)
    allowed_values = optional(list(string))
    denied_values  = optional(list(string))
    parameters     = optional(string)
    reset          = optional(bool)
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
      enforce        = optional(bool)
      allow_all      = optional(bool)
      deny_all       = optional(bool)
      allowed_values = optional(list(string))
      denied_values  = optional(list(string))
      parameters     = optional(string)
      reset          = optional(bool)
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
    overrides = optional(map(object({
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
    condition = alltrue(flatten([
      for _, policy in var.org_policies : concat(
        [
          for s in compact([
            "live",
            policy.dry_run != null ? "dry_run" : "",
            ]) : (
            s == "live" ? (
              policy.rules == null || (
                policy.enforce == null &&
                policy.allow_all == null &&
                policy.deny_all == null &&
                policy.allowed_values == null &&
                policy.denied_values == null &&
                policy.parameters == null
              )
              ) : (
              policy.dry_run.rules == null || (
                policy.dry_run.enforce == null &&
                policy.dry_run.allow_all == null &&
                policy.dry_run.deny_all == null &&
                policy.dry_run.allowed_values == null &&
                policy.dry_run.denied_values == null &&
                policy.dry_run.parameters == null
              )
            )
          )
        ],
        flatten([
          for _, ov in policy.overrides : [
            for s in compact([
              "live",
              ov.dry_run != null ? "dry_run" : "",
              ]) : (
              s == "live" ? (
                ov.rules == null || (
                  ov.enforce == null &&
                  ov.allow_all == null &&
                  ov.deny_all == null &&
                  ov.allowed_values == null &&
                  ov.denied_values == null &&
                  ov.parameters == null
                )
                ) : (
                ov.dry_run.rules == null || (
                  ov.dry_run.enforce == null &&
                  ov.dry_run.allow_all == null &&
                  ov.dry_run.deny_all == null &&
                  ov.dry_run.allowed_values == null &&
                  ov.dry_run.denied_values == null &&
                  ov.dry_run.parameters == null
                )
              )
            )
          ]
        ])
      )
    ]))
    error_message = "In org_policies (including dry_run and overrides), do not combine 'rules' with shorthand fields (enforce, allow_all, deny_all, allowed_values, denied_values, parameters)."
  }

  validation {
    condition = alltrue(flatten([
      for _, policy in var.org_policies : concat(
        [
          policy.reset != true || (
            policy.rules == null &&
            policy.enforce == null &&
            policy.allow_all == null &&
            policy.deny_all == null &&
            policy.allowed_values == null &&
            policy.denied_values == null &&
            policy.parameters == null
          ),
          policy.dry_run == null || policy.dry_run.reset != true || (
            policy.dry_run.rules == null &&
            policy.dry_run.enforce == null &&
            policy.dry_run.allow_all == null &&
            policy.dry_run.deny_all == null &&
            policy.dry_run.allowed_values == null &&
            policy.dry_run.denied_values == null &&
            policy.dry_run.parameters == null
          ),
        ],
        flatten([
          for _, ov in policy.overrides : [
            ov.reset != true || (
              ov.rules == null &&
              ov.enforce == null &&
              ov.allow_all == null &&
              ov.deny_all == null &&
              ov.allowed_values == null &&
              ov.denied_values == null &&
              ov.parameters == null
            ),
            ov.dry_run == null || ov.dry_run.reset != true || (
              ov.dry_run.rules == null &&
              ov.dry_run.enforce == null &&
              ov.dry_run.allow_all == null &&
              ov.dry_run.deny_all == null &&
              ov.dry_run.allowed_values == null &&
              ov.dry_run.denied_values == null &&
              ov.dry_run.parameters == null
            ),
          ]
        ])
      )
    ]))
    error_message = "In org_policies (including dry_run and overrides), reset = true cannot be combined with rules or shorthand rule fields."
  }

  validation {
    condition = alltrue(flatten([
      for _, policy in var.org_policies : [
        for rule in concat(
          [{
            enforce        = policy.enforce
            allow_all      = policy.allow_all
            deny_all       = policy.deny_all
            allowed_values = policy.allowed_values
            denied_values  = policy.denied_values
          }],
          coalesce(policy.rules, []),
          policy.dry_run != null ? concat(
            [{
              enforce        = policy.dry_run.enforce
              allow_all      = policy.dry_run.allow_all
              deny_all       = policy.dry_run.deny_all
              allowed_values = policy.dry_run.allowed_values
              denied_values  = policy.dry_run.denied_values
            }],
            coalesce(policy.dry_run.rules, []),
          ) : [],
          flatten([
            for _, ov in policy.overrides : concat(
              [{
                enforce        = ov.enforce
                allow_all      = ov.allow_all
                deny_all       = ov.deny_all
                allowed_values = ov.allowed_values
                denied_values  = ov.denied_values
              }],
              coalesce(ov.rules, []),
              ov.dry_run != null ? concat(
                [{
                  enforce        = ov.dry_run.enforce
                  allow_all      = ov.dry_run.allow_all
                  deny_all       = ov.dry_run.deny_all
                  allowed_values = ov.dry_run.allowed_values
                  denied_values  = ov.dry_run.denied_values
                }],
                coalesce(ov.dry_run.rules, []),
              ) : [],
            )
          ])
          ) : (
          (rule.allow_all == null || rule.allow_all == true) &&
          (rule.deny_all == null || rule.deny_all == true) &&
          (rule.enforce == null || (rule.allow_all == null && rule.deny_all == null && rule.allowed_values == null && rule.denied_values == null)) &&
          (rule.allow_all == null || (rule.deny_all == null && rule.allowed_values == null && rule.denied_values == null)) &&
          (rule.deny_all == null || (rule.allowed_values == null && rule.denied_values == null))
        )
      ]
    ]))
    error_message = "In org_policies, allow_all/deny_all must be true or null (not false), and enforce, allow_all, deny_all, and allowed_values/denied_values cannot be combined on the same rule."
  }
}

variable "essential_contacts" {
  description = <<-EOT
    Organization-level Essential Contacts, keyed by email address (literal
    `DOMAIN` substring is replaced with the organization domain). Defaults to
    `language_tag = "en-US"` and `notification_category_subscriptions = ["ALL"]`.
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
    keyed by Cloud Identity group email (literal `DOMAIN` substring is replaced
    with the organization domain). Passing `{}` for a group exempts its members
    from reauthentication (`session_length = "0s"`, `session_length_enabled = false`)
    for both `"Google Cloud SDK"` and `"Cloud Console"`.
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
    `short_name`. Each tag key and nested tag value supports optional
    authoritative `iam_policy` (null = unmanaged) or mutually exclusive additive
    `iam_members` (e.g. `roles/resourcemanager.tagUser`). Each nested `values`
    map is keyed by value name (using `short_name` if provided, otherwise the
    map key). Member strings replace literal `DOMAIN` and `ORG_ID` substrings.
  EOT
  type = map(object({
    description  = optional(string)
    purpose      = optional(string)
    purpose_data = optional(map(string))
    iam_policy   = optional(map(list(string)))
    iam_members  = optional(map(list(string)), {})
    values = optional(map(object({
      short_name  = optional(string)
      description = optional(string)
      iam_policy  = optional(map(list(string)))
      iam_members = optional(map(list(string)), {})
    })), {})
  }))
  default = {}
}

variable "log_sinks" {
  description = <<-EOT
    Organization-level Cloud Logging sinks, keyed by sink name.
    `include_children` defaults to `true`; `intercept_children` defaults to
    `false`. Set `bigquery_options = { use_partitioned_tables = true }` when
    routing to a BigQuery dataset.
  EOT
  type = map(object({
    destination        = string
    description        = optional(string)
    filter             = optional(string)
    include_children   = optional(bool, true)
    intercept_children = optional(bool, false)
    disabled           = optional(bool, false)
    bigquery_options = optional(object({
      use_partitioned_tables = bool
    }))
    exclusions = optional(list(object({
      name        = string
      filter      = string
      description = optional(string)
      disabled    = optional(bool, false)
    })), [])
  }))
  default = {}
}
