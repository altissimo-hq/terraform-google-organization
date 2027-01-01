# Altissimo - Google Cloud Organization (Terraform Module)

[![Validate](https://github.com/altissimo-hq/terraform-google-organization/actions/workflows/validate.yaml/badge.svg)](https://github.com/altissimo-hq/terraform-google-organization/actions/workflows/validate.yaml)
[![Terraform Registry](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fregistry.terraform.io%2Fv1%2Fmodules%2Faltissimo-hq%2Forganization%2Fgoogle&query=%24.version&label=Terraform%20Registry&prefix=v&logo=terraform&logoColor=white&color=7B42BC)](https://registry.terraform.io/modules/altissimo-hq/organization/google/latest)
[![Downloads](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fregistry.terraform.io%2Fv1%2Fmodules%2Faltissimo-hq%2Forganization%2Fgoogle&query=%24.downloads&label=downloads&color=blue)](https://registry.terraform.io/modules/altissimo-hq/organization/google/latest)
[![Terraform >=1.3](https://img.shields.io/badge/Terraform-%3E%3D1.3-844FBA?logo=terraform&logoColor=white)](https://github.com/altissimo-hq/terraform-google-organization/blob/main/versions.tf)
[![Google Provider >=6.45](https://img.shields.io/badge/google-%3E%3D6.45-4285F4?logo=googlecloud&logoColor=white)](https://registry.terraform.io/providers/hashicorp/google/latest)
[![Agent Skill](https://img.shields.io/badge/Agent_Skill-altissimo--hq%2Fagent--skills-0A7EA4)](https://github.com/altissimo-hq/agent-skills)
[![License](https://img.shields.io/github/license/altissimo-hq/terraform-google-organization)](https://github.com/altissimo-hq/terraform-google-organization/blob/main/LICENSE)

A composable Terraform module for managing an existing Google Cloud organization: organization IAM and audit logging, folders (up to two levels) with per-folder IAM, Org Policy v2 constraints and per-project/folder overrides, Essential Contacts, Cloud Session Controls, Resource Manager tags, organization log sinks, and optional metadata JSON export.

Every capability is opt-in by default—passing only `domain` looks up the organization and manages nothing else until you configure it.

Published on the Terraform Registry as [`altissimo-hq/organization/google`](https://registry.terraform.io/modules/altissimo-hq/organization/google).

## Usage

```hcl
# Org policies, Essential Contacts, and Cloud Session Controls require a quota
# project when Terraform runs with user credentials (ADC). Set billing_project
# and user_project_override = true, or impersonate a service account instead.
provider "google" {
  billing_project       = "example-terraform"
  user_project_override = true
}

module "organization" {
  source  = "altissimo-hq/organization/google"
  version = "~> 5.0"

  domain = "example.com"

  iam_policy = {
    "roles/accesscontextmanager.gcpAccessAdmin" = ["user:admin@DOMAIN"]
    "roles/billing.creator"                     = ["domain:DOMAIN"]
    "roles/orgpolicy.policyAdmin"               = ["user:admin@DOMAIN"]
    "roles/resourcemanager.organizationAdmin"   = ["group:gcp-organization-admins@DOMAIN"]
    "roles/resourcemanager.projectCreator"      = ["domain:DOMAIN"]
  }

  audit_configs = [
    {
      service   = "allServices"
      log_types = ["ADMIN_READ", "DATA_READ", "DATA_WRITE"]
    }
  ]

  folders = {
    Core = {}
    Non-Production = {
      children = {
        Shared = {}
      }
    }
    Production = {
      iam_policy = {
        "roles/compute.admin" = ["group:gcp-devops@DOMAIN"]
      }
      children = {
        Shared = {}
      }
    }
  }

  org_policies = {
    "compute.requireOsLogin"             = { enforce = true }
    "compute.skipDefaultNetworkCreation" = { enforce = true }
    "storage.uniformBucketLevelAccess"   = { enforce = true }
    "iam.disableServiceAccountKeyCreation" = {
      enforce = true
      overrides = {
        "projects/example-gam" = { enforce = false }
      }
    }
    "essentialcontacts.allowedContactDomains" = {
      allowed_values = ["@DOMAIN"]
    }
  }

  essential_contacts = {
    "ops@DOMAIN" = {}
  }

  session_control_bindings = {
    "gcp-session-exempt@DOMAIN" = {}
  }

  tags = {
    environment = {
      description = "Environment designation for projects"
      values = {
        development = { description = "Development environment" }
        production  = { description = "Production environment" }
      }
    }
  }
}
```

See [examples/basic](examples/basic/main.tf) and [examples/full](examples/full/main.tf) for complete configurations.

## Things to know

* **Everything is opt-in by default.** Passing only `domain` creates zero resources. Authoritative IAM (`iam_policy`), audit logs (`audit_configs`), `folders`, `org_policies`, `essential_contacts`, `session_control_bindings`, `tags`, `log_sinks`, and `metadata_export` are all disabled until configured.
* **Authoritative vs. additive IAM:**
  * `iam_policy` (`null` by default) uses `google_organization_iam_policy`. Any map—even `{}`—replaces **every** binding (and audit config) on the organization, so list every admin, group, domain, and org service agent to keep. Roles with empty member lists are automatically filtered out.
  * `iam_members` (`{}` by default) uses `google_organization_iam_member` additively. It is mutually exclusive with `iam_policy`.
  * The same `iam_policy` vs. `iam_members` pattern applies to every folder and second-level subfolder under `folders`.
* **Audit logging is opt-in:** `audit_configs` defaults to `[]`. Enabling `DATA_READ` / `DATA_WRITE` on `allServices` can incur Cloud Logging ingestion charges on busy projects. When `iam_policy` is set, `audit_configs` is embedded inside the authoritative policy; when `iam_policy` is `null`, standalone `google_organization_iam_audit_config` resources are created.
* **Placeholders:**
  * `DOMAIN` is replaced with `var.domain` in IAM members, `essential_contacts` keys, `session_control_bindings` keys, and `org_policies` values.
  * `ORG_ID` is replaced with the numeric organization ID in IAM members and `org_policies` values (for example `serviceAccount:service-org-ORG_ID@security-center-api.iam.gserviceaccount.com` or `under:organizations/ORG_ID`).
  * `CUSTOMER_ID` is replaced with the Cloud Identity customer ID in `org_policies` values (for example `is:CUSTOMER_ID` for `iam.allowedPolicyMemberDomains`).
* **Provider quota project:** The module declares no `provider` block. Org Policy v2 (`org_policies`), Essential Contacts (`essential_contacts`), and Cloud Session Controls (`session_control_bindings`) require a quota project when running with user credentials—set `billing_project` and `user_project_override = true` on your `google` provider, or impersonate a service account whose project has those APIs enabled.
* **Internal ordering:** Folders, org policies, session controls, tags, and log sinks wait for org IAM changes first; Essential Contacts also waits for org policies so `essentialcontacts.allowedContactDomains` is in place before new external contacts are added.
* **Upgrading from 4.x (`v5.0.0`):** `v5.0.0` is a greenfield redesign focused on day-2 organization management. Cloud Identity group creation (`groups`), shared project creation (`projects`), and the Terraform bootstrap project (`create_terraform_project`) have been removed—manage Cloud Identity groups with [`altissimo-hq/group/google`](https://registry.terraform.io/modules/altissimo-hq/group/google) and projects with [`altissimo-hq/project/google`](https://registry.terraform.io/modules/altissimo-hq/project/google). Existing `v4.x` users should stay pinned to `~> 4.0` unless migrating to the new interface with `moved` blocks / `terraform state rm`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 6.45 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | >= 6.45 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [google_access_context_manager_gcp_user_access_binding.session_controls](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/access_context_manager_gcp_user_access_binding) | resource |
| [google_essential_contacts_contact.contacts](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/essential_contacts_contact) | resource |
| [google_folder.folders](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/folder) | resource |
| [google_folder.subfolders](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/folder) | resource |
| [google_folder_iam_member.folders](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/folder_iam_member) | resource |
| [google_folder_iam_member.subfolders](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/folder_iam_member) | resource |
| [google_folder_iam_policy.folders](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/folder_iam_policy) | resource |
| [google_folder_iam_policy.subfolders](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/folder_iam_policy) | resource |
| [google_logging_organization_sink.sinks](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/logging_organization_sink) | resource |
| [google_org_policy_policy.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/org_policy_policy) | resource |
| [google_org_policy_policy.overrides](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/org_policy_policy) | resource |
| [google_organization_iam_audit_config.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/organization_iam_audit_config) | resource |
| [google_organization_iam_member.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/organization_iam_member) | resource |
| [google_organization_iam_policy.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/organization_iam_policy) | resource |
| [google_storage_bucket_object.metadata](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket_object) | resource |
| [google_tags_tag_key.keys](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/tags_tag_key) | resource |
| [google_tags_tag_value.values](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/tags_tag_value) | resource |
| [google_cloud_identity_group_lookup.session_controls](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/cloud_identity_group_lookup) | data source |
| [google_iam_policy.folders](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/iam_policy) | data source |
| [google_iam_policy.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/iam_policy) | data source |
| [google_iam_policy.subfolders](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/iam_policy) | data source |
| [google_organization.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/organization) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_audit_configs"></a> [audit\_configs](#input\_audit\_configs) | Cloud Audit Logs configurations for the organization (e.g.<br/>`[{ service = "allServices", log_types = ["ADMIN_READ", "DATA_READ", "DATA_WRITE"] }]`).<br/>Defaults to `[]` (no audit log configuration managed). When `iam_policy` is<br/>set, these are embedded in the authoritative IAM policy; when `iam_policy`<br/>is `null`, standalone `google_organization_iam_audit_config` resources are<br/>created. `exempted_members` supports `DOMAIN` and `ORG_ID` placeholders. | <pre>list(object({<br/>    service          = string<br/>    log_types        = list(string)<br/>    exempted_members = optional(list(string), [])<br/>  }))</pre> | `[]` | no |
| <a name="input_domain"></a> [domain](#input\_domain) | Cloud Identity or Google Workspace domain name for the organization (e.g. example.com). | `string` | n/a | yes |
| <a name="input_essential_contacts"></a> [essential\_contacts](#input\_essential\_contacts) | Organization-level Essential Contacts, keyed by email address (`DOMAIN` is<br/>replaced with `var.domain`). Defaults to `language_tag = "en-US"` and<br/>`notification_category_subscriptions = ["ALL"]`. | <pre>map(object({<br/>    language_tag                        = optional(string, "en-US")<br/>    notification_category_subscriptions = optional(list(string), ["ALL"])<br/>  }))</pre> | `{}` | no |
| <a name="input_folder_deletion_protection"></a> [folder\_deletion\_protection](#input\_folder\_deletion\_protection) | Default deletion\_protection value for folders and subfolders (defaults to true, matching the Google provider). | `bool` | `true` | no |
| <a name="input_folders"></a> [folders](#input\_folders) | Top-level folders directly under the organization, keyed by folder name,<br/>with optional nested `children` (second-level folders) and per-folder IAM.<br/>`display_name` defaults to the map key. `iam_policy` is authoritative when<br/>non-null (even `{}`) and unmanaged when `null` (default); `iam_members` is<br/>additive and mutually exclusive with `iam_policy`. Member strings support<br/>`DOMAIN` and `ORG_ID` placeholders. | <pre>map(object({<br/>    display_name        = optional(string)<br/>    deletion_protection = optional(bool)<br/>    iam_policy          = optional(map(list(string)))<br/>    iam_members         = optional(map(list(string)), {})<br/>    children = optional(map(object({<br/>      display_name        = optional(string)<br/>      deletion_protection = optional(bool)<br/>      iam_policy          = optional(map(list(string)))<br/>      iam_members         = optional(map(list(string)), {})<br/>    })), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_iam_members"></a> [iam\_members](#input\_iam\_members) | Additive IAM bindings for the organization: a map of role to list of<br/>members. Ensures each role/member pair is present without removing other<br/>bindings on the organization. Mutually exclusive with `iam_policy`. Member<br/>strings support `DOMAIN` and `ORG_ID` placeholders. | `map(list(string))` | `{}` | no |
| <a name="input_iam_policy"></a> [iam\_policy](#input\_iam\_policy) | Authoritative IAM policy for the organization: a map of role to list of<br/>members. When set (even to `{}`), it replaces every binding on the<br/>organization—list every admin, group, domain, and service agent to keep.<br/>`null` (the default) leaves the organization's authoritative IAM policy<br/>unmanaged. Mutually exclusive with `iam_members`. Member strings support<br/>`DOMAIN` and `ORG_ID` placeholders. | `map(list(string))` | `null` | no |
| <a name="input_log_sinks"></a> [log\_sinks](#input\_log\_sinks) | Organization-level Cloud Logging sinks, keyed by sink name.<br/>`include_children` defaults to `true`. | <pre>map(object({<br/>    destination      = string<br/>    description      = optional(string)<br/>    filter           = optional(string)<br/>    include_children = optional(bool, true)<br/>    disabled         = optional(bool, false)<br/>    exclusions = optional(list(object({<br/>      name        = string<br/>      filter      = string<br/>      description = optional(string)<br/>      disabled    = optional(bool, false)<br/>    })), [])<br/>  }))</pre> | `{}` | no |
| <a name="input_metadata_export"></a> [metadata\_export](#input\_metadata\_export) | Optional configuration to export organization metadata (`organization_id`,<br/>`directory_customer_id`, `domain`, `folders`, `tags`, merged with<br/>`extra_data`) as a JSON object in a GCS bucket for downstream Terraform<br/>configs. `null` (the default) disables the export. | <pre>object({<br/>    bucket      = string<br/>    object_name = optional(string, "org.json")<br/>    extra_data  = optional(map(any), {})<br/>  })</pre> | `null` | no |
| <a name="input_org_policies"></a> [org\_policies](#input\_org\_policies) | Organization policies (Org Policy v2 API), keyed by constraint name without<br/>the `constraints/` prefix (for example `compute.requireOsLogin` or<br/>`iam.allowedPolicyMemberDomains`). Use shorthand fields (`enforce`,<br/>`allow_all`, `deny_all`, `allowed_values`, `denied_values`) for a single<br/>unconditional rule, `rules` for multiple or conditional rules, or `reset` to<br/>reset the policy. Per-project and per-folder exceptions can be set under<br/>`overrides`, keyed by `projects/<id>`, `folders/<id>`, or `folder:<key>`<br/>(referencing a folder or `Parent/Child` subfolder created by this module).<br/>List values support `DOMAIN`, `ORG_ID`, and `CUSTOMER_ID` placeholders. | <pre>map(object({<br/>    enforce        = optional(bool)<br/>    allow_all      = optional(bool)<br/>    deny_all       = optional(bool)<br/>    allowed_values = optional(list(string))<br/>    denied_values  = optional(list(string))<br/>    reset          = optional(bool)<br/>    rules = optional(list(object({<br/>      enforce        = optional(bool)<br/>      allow_all      = optional(bool)<br/>      deny_all       = optional(bool)<br/>      allowed_values = optional(list(string))<br/>      denied_values  = optional(list(string))<br/>      condition = optional(object({<br/>        expression  = string<br/>        title       = optional(string)<br/>        description = optional(string)<br/>        location    = optional(string)<br/>      }))<br/>    })))<br/>    overrides = optional(map(object({<br/>      enforce             = optional(bool)<br/>      allow_all           = optional(bool)<br/>      deny_all            = optional(bool)<br/>      allowed_values      = optional(list(string))<br/>      denied_values       = optional(list(string))<br/>      inherit_from_parent = optional(bool)<br/>      reset               = optional(bool)<br/>      rules = optional(list(object({<br/>        enforce        = optional(bool)<br/>        allow_all      = optional(bool)<br/>        deny_all       = optional(bool)<br/>        allowed_values = optional(list(string))<br/>        denied_values  = optional(list(string))<br/>        condition = optional(object({<br/>          expression  = string<br/>          title       = optional(string)<br/>          description = optional(string)<br/>          location    = optional(string)<br/>        }))<br/>      })))<br/>    })), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_session_control_bindings"></a> [session\_control\_bindings](#input\_session\_control\_bindings) | Cloud Session Control bindings (`google_access_context_manager_gcp_user_access_binding`),<br/>keyed by Cloud Identity group email (`DOMAIN` is replaced with `var.domain`).<br/>Passing `{}` for a group exempts its members from reauthentication<br/>(`session_length = "0s"`, `session_length_enabled = false`) for both<br/>`"Google Cloud SDK"` and `"Cloud Console"`. | <pre>map(object({<br/>    applications           = optional(list(string), ["Google Cloud SDK", "Cloud Console"])<br/>    session_length         = optional(string, "0s")<br/>    session_length_enabled = optional(bool, false)<br/>    session_reauth_method  = optional(string, "LOGIN")<br/>    use_oidc_max_age       = optional(bool, false)<br/>  }))</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Organization-level Resource Manager tag keys and values, keyed by tag key<br/>`short_name`. Each nested `values` map is keyed by value name (using<br/>`short_name` if provided, otherwise the map key). | <pre>map(object({<br/>    description  = optional(string)<br/>    purpose      = optional(string)<br/>    purpose_data = optional(map(string))<br/>    values = optional(map(object({<br/>      short_name  = optional(string)<br/>      description = optional(string)<br/>    })), {})<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_directory_customer_id"></a> [directory\_customer\_id](#output\_directory\_customer\_id) | Cloud Identity / Google Workspace customer ID for the organization. |
| <a name="output_domain"></a> [domain](#output\_domain) | Domain name of the organization. |
| <a name="output_folder_ids"></a> [folder\_ids](#output\_folder\_ids) | Flat map of all top-level (`<name>`) and second-level (`<parent>/<child>`) folder resource names (`folders/<id>`). |
| <a name="output_folders"></a> [folders](#output\_folders) | Top-level google\_folder resources, keyed by folder key. |
| <a name="output_iam_policy_bindings"></a> [iam\_policy\_bindings](#output\_iam\_policy\_bindings) | Resolved authoritative organization IAM bindings (empty map when iam\_policy is null). |
| <a name="output_iam_policy_etag"></a> [iam\_policy\_etag](#output\_iam\_policy\_etag) | ETag of the authoritative organization IAM policy, or null when iam\_policy is unmanaged. |
| <a name="output_log_sinks"></a> [log\_sinks](#output\_log\_sinks) | Organization log sinks, keyed by sink name (including writer\_identity for granting destination IAM). |
| <a name="output_metadata_export_object"></a> [metadata\_export\_object](#output\_metadata\_export\_object) | GCS object path (`gs://<bucket>/<name>`) of the exported metadata JSON, or null when metadata\_export is null. |
| <a name="output_org"></a> [org](#output\_org) | Google Organization data source object. |
| <a name="output_org_id"></a> [org\_id](#output\_org\_id) | Numeric Google Cloud organization ID. |
| <a name="output_org_name"></a> [org\_name](#output\_org\_name) | Full resource name of the organization (`organizations/<org_id>`). |
| <a name="output_subfolders"></a> [subfolders](#output\_subfolders) | Second-level google\_folder resources, keyed by `<parent>/<child>`. |
| <a name="output_tag_keys"></a> [tag\_keys](#output\_tag\_keys) | Organization tag key resources, keyed by short\_name. |
| <a name="output_tag_value_ids"></a> [tag\_value\_ids](#output\_tag\_value\_ids) | Flat map of `<tag_key>/<value_key>` to tag value ID (`tagValues/<id>`). |
| <a name="output_tag_values"></a> [tag\_values](#output\_tag\_values) | Organization tag value resources, keyed by `<tag_key>/<value_key>`. |
<!-- END_TF_DOCS -->

## Using this module with an AI agent

Altissimo publishes an [agent skill](https://github.com/altissimo-hq/agent-skills) for its
Terraform modules. It teaches AI coding agents how this module behaves, what to check
before an apply, how to upgrade it, and how to report a problem.

- **Claude Code:** `/plugin marketplace add altissimo-hq/agent-skills`, then
  `/plugin install terraform-modules@altissimo-skills`
- **Codex:** `codex plugin marketplace add https://github.com/altissimo-hq/agent-skills.git`,
  then `codex plugin add terraform-modules@altissimo-skills`
- **Other agents:** see the [agent-skills README](https://github.com/altissimo-hq/agent-skills#readme).
