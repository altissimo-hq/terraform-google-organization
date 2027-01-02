# Organization Presets (Data-Only Submodule)

A pure data submodule (no providers, no resources, no state) that outputs opinionated, enterprise-foundation maps you can pass directly into [`altissimo-hq/organization/google`](../../README.md) or compose with `merge()`.

## Usage

```hcl
module "presets" {
  source  = "altissimo-hq/organization/google//modules/presets"
  version = "~> 5.0"

  allowed_contact_domains = ["@DOMAIN", "@partner.example"]

  org_policy_overrides = {
    "iam.disableServiceAccountKeyCreation" = {
      "projects/example-gam" = { enforce = false }
    }
  }

  extra_iam_policy = {
    "roles/accesscontextmanager.gcpAccessAdmin" = ["user:admin@DOMAIN"]
    "roles/essentialcontacts.admin"             = ["user:admin@DOMAIN"]
    "roles/resourcemanager.organizationAdmin"   = ["user:admin@DOMAIN"]
  }
}

module "organization" {
  source  = "altissimo-hq/organization/google"
  version = "~> 5.0"

  domain                   = "example.com"
  iam_policy               = module.presets.iam_policy_gcp_groups
  audit_configs            = module.presets.audit_configs_all_services
  org_policies             = merge(module.presets.org_policies_baseline, module.presets.org_policies_strict_dry_run)
  tags                     = module.presets.tags_environment
  session_control_bindings = module.presets.session_control_exempt

  essential_contacts = {
    "ops@DOMAIN" = {}
  }
}
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |

## Providers

No providers.

## Modules

No modules.

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_allowed_contact_domains"></a> [allowed\_contact\_domains](#input\_allowed\_contact\_domains) | Domain suffixes allowed by `essentialcontacts.allowedContactDomains` in<br/>`org_policies_baseline` (for example `["@DOMAIN", "@partner.example"]`).<br/>Pass `[]` to omit `essentialcontacts.allowedContactDomains` from the baseline. | `list(string)` | <pre>[<br/>  "@DOMAIN"<br/>]</pre> | no |
| <a name="input_allowed_policy_member_domains"></a> [allowed\_policy\_member\_domains](#input\_allowed\_policy\_member\_domains) | Customer ID values allowed by `iam.allowedPolicyMemberDomains` in<br/>`org_policies_baseline` (for example `["is:CUSTOMER_ID"]`). Empty by default,<br/>which omits `iam.allowedPolicyMemberDomains` so public Cloud Run / GCS or<br/>external collaborators are not blocked unexpectedly. | `list(string)` | `[]` | no |
| <a name="input_environment_tag_values"></a> [environment\_tag\_values](#input\_environment\_tag\_values) | Tag values nested under the `environment` key in `tags_environment`. | <pre>map(object({<br/>    short_name  = optional(string)<br/>    description = optional(string)<br/>  }))</pre> | <pre>{<br/>  "development": {<br/>    "description": "Development environment."<br/>  },<br/>  "production": {<br/>    "description": "Production environment."<br/>  },<br/>  "staging": {<br/>    "description": "Staging environment."<br/>  }<br/>}</pre> | no |
| <a name="input_exclude_gcp_groups"></a> [exclude\_gcp\_groups](#input\_exclude\_gcp\_groups) | Standard `gcp-*` group short names (before `@DOMAIN`) to omit from `iam_policy_gcp_groups` (for example `["gcp-logging-admins", "gcp-monitoring-admins"]`). | `list(string)` | `[]` | no |
| <a name="input_exclude_org_policies"></a> [exclude\_org\_policies](#input\_exclude\_org\_policies) | Constraint names (without the `constraints/` prefix) to omit from `org_policies_baseline`, `org_policies_baseline_dry_run`, `org_policies_strict`, and `org_policies_strict_dry_run`. | `list(string)` | `[]` | no |
| <a name="input_extra_iam_policy"></a> [extra\_iam\_policy](#input\_extra\_iam\_policy) | Additional organization-level IAM bindings (`role => [members]`) to<br/>union-merge and deduplicate per role into `iam_policy_gcp_groups`. Use this<br/>instead of HCL `merge()` so shared roles (such as<br/>`roles/resourcemanager.organizationAdmin`) combine members rather than<br/>overwriting each other. | `map(list(string))` | `{}` | no |
| <a name="input_include_domain_project_creator"></a> [include\_domain\_project\_creator](#input\_include\_domain\_project\_creator) | When `true` (default), `iam_policy_gcp_groups` grants `domain:DOMAIN` both `roles/billing.creator` and `roles/resourcemanager.projectCreator`. | `bool` | `true` | no |
| <a name="input_org_policy_overrides"></a> [org\_policy\_overrides](#input\_org\_policy\_overrides) | Per-project or per-folder overrides to attach to matching policies in<br/>`org_policies_baseline` and `org_policies_strict`, keyed by constraint name<br/>and then by override target (`projects/<id>`, `folders/<id>`, or<br/>`folder:<key>`). | <pre>map(map(object({<br/>    enforce             = optional(bool)<br/>    allow_all           = optional(bool)<br/>    deny_all            = optional(bool)<br/>    allowed_values      = optional(list(string))<br/>    denied_values       = optional(list(string))<br/>    parameters          = optional(string)<br/>    inherit_from_parent = optional(bool)<br/>    reset               = optional(bool)<br/>    rules = optional(list(object({<br/>      enforce        = optional(bool)<br/>      allow_all      = optional(bool)<br/>      deny_all       = optional(bool)<br/>      allowed_values = optional(list(string))<br/>      denied_values  = optional(list(string))<br/>      parameters     = optional(string)<br/>      condition = optional(object({<br/>        expression  = string<br/>        title       = optional(string)<br/>        description = optional(string)<br/>        location    = optional(string)<br/>      }))<br/>    })))<br/>    dry_run = optional(object({<br/>      enforce             = optional(bool)<br/>      allow_all           = optional(bool)<br/>      deny_all            = optional(bool)<br/>      allowed_values      = optional(list(string))<br/>      denied_values       = optional(list(string))<br/>      parameters          = optional(string)<br/>      inherit_from_parent = optional(bool)<br/>      reset               = optional(bool)<br/>      rules = optional(list(object({<br/>        enforce        = optional(bool)<br/>        allow_all      = optional(bool)<br/>        deny_all       = optional(bool)<br/>        allowed_values = optional(list(string))<br/>        denied_values  = optional(list(string))<br/>        parameters     = optional(string)<br/>        condition = optional(object({<br/>          expression  = string<br/>          title       = optional(string)<br/>          description = optional(string)<br/>          location    = optional(string)<br/>        }))<br/>      })))<br/>    }))<br/>  })))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_audit_configs_admin_read"></a> [audit\_configs\_admin\_read](#output\_audit\_configs\_admin\_read) | Cloud Audit Logs configuration enabling only `ADMIN_READ` on `allServices` (avoids Data Access log ingestion costs). |
| <a name="output_audit_configs_all_services"></a> [audit\_configs\_all\_services](#output\_audit\_configs\_all\_services) | Cloud Audit Logs configuration enabling `ADMIN_READ`, `DATA_READ`, and `DATA_WRITE` on `allServices`. |
| <a name="output_iam_policy_gcp_groups"></a> [iam\_policy\_gcp\_groups](#output\_iam\_policy\_gcp\_groups) | Standard `gcp-*` Cloud Identity group organization IAM bindings (`role => [members]` using `DOMAIN` placeholders), union-merged and deduplicated with `extra_iam_policy`. |
| <a name="output_org_policies_baseline"></a> [org\_policies\_baseline](#output\_org\_policies\_baseline) | Enterprise-foundation baseline organization policies map ready to pass to the root module's `org_policies` input. |
| <a name="output_org_policies_baseline_dry_run"></a> [org\_policies\_baseline\_dry\_run](#output\_org\_policies\_baseline\_dry\_run) | Dry-run (`dry_run_spec`) version of `org_policies_baseline` for auditing existing orgs before enforcing. |
| <a name="output_org_policies_strict"></a> [org\_policies\_strict](#output\_org\_policies\_strict) | Stricter organization policies (`compute.disableSerialPortAccess`, `compute.vmExternalIpAccess` deny\_all, `sql.restrictPublicIp`) ready to merge into `org_policies`. |
| <a name="output_org_policies_strict_dry_run"></a> [org\_policies\_strict\_dry\_run](#output\_org\_policies\_strict\_dry\_run) | Dry-run (`dry_run_spec`) version of `org_policies_strict` for auditing violations before enforcing. |
| <a name="output_session_control_exempt"></a> [session\_control\_exempt](#output\_session\_control\_exempt) | Cloud Session Control binding map exempting `gcp-session-exempt@DOMAIN` from reauthentication on Google Cloud SDK and Cloud Console. |
| <a name="output_tags_environment"></a> [tags\_environment](#output\_tags\_environment) | Standard `environment` Resource Manager tag key and values map ready to pass to the root module's `tags` input. |
<!-- END_TF_DOCS -->
