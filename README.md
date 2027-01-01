# Altissimo - Google Cloud Organization (Terraform Module)

[![Validate](https://github.com/altissimo-hq/terraform-google-organization/actions/workflows/validate.yaml/badge.svg)](https://github.com/altissimo-hq/terraform-google-organization/actions/workflows/validate.yaml)
[![Terraform Registry](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fregistry.terraform.io%2Fv1%2Fmodules%2Faltissimo-hq%2Forganization%2Fgoogle&query=%24.version&label=Terraform%20Registry&prefix=v&logo=terraform&logoColor=white&color=7B42BC)](https://registry.terraform.io/modules/altissimo-hq/organization/google/latest)
[![Downloads](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fregistry.terraform.io%2Fv1%2Fmodules%2Faltissimo-hq%2Forganization%2Fgoogle&query=%24.downloads&label=downloads&color=blue)](https://registry.terraform.io/modules/altissimo-hq/organization/google/latest)
[![Terraform >=1.3](https://img.shields.io/badge/Terraform-%3E%3D1.3-844FBA?logo=terraform&logoColor=white)](https://github.com/altissimo-hq/terraform-google-organization/blob/main/versions.tf)
[![Google Provider >=6.0](https://img.shields.io/badge/google-%3E%3D6.0-4285F4?logo=googlecloud&logoColor=white)](https://registry.terraform.io/providers/hashicorp/google/latest)
[![Agent Skill](https://img.shields.io/badge/Agent_Skill-altissimo--hq%2Fagent--skills-0A7EA4)](https://github.com/altissimo-hq/agent-skills)
[![License](https://img.shields.io/github/license/altissimo-hq/terraform-google-organization)](https://github.com/altissimo-hq/terraform-google-organization/blob/main/LICENSE)

A Terraform module that sets up an existing Google Cloud organization: its organization IAM policy, Cloud Identity groups, top-level folders, a set of shared projects and, optionally, a Terraform project with a service account and state bucket.

Published on the Terraform Registry as [`altissimo-hq/organization/google`](https://registry.terraform.io/modules/altissimo-hq/organization/google).

## Usage

```hcl
# Cloud Identity groups need a quota project when Terraform runs with user
# credentials (gcloud auth application-default login). Use a project that has
# cloudidentity.googleapis.com enabled, or impersonate a service account instead.
provider "google" {
  billing_project       = "example-terraform"
  user_project_override = true
}

module "organization" {
  source  = "altissimo-hq/organization/google"
  version = "~> 4.0"

  billing_account = "000000-000000-000000"
  domain          = "example.com"
  project_prefix  = "example"

  folders  = {}
  projects = {}
}
```

## Things to know

* **The organization IAM policy is authoritative.** `google_organization_iam_policy` replaces every role on the organization with the roles built from `admin_roles`, `domain_roles` and each group's `roles`, and turns on all audit logs. Anything granted outside this module is removed. Read the plan carefully, especially in an organization that already has IAM set up.
* **All audit logs means data access logs too.** The policy turns on `ADMIN_READ`, `DATA_READ` and `DATA_WRITE` for every service. Data access logs can be large, and Cloud Logging bills for ingestion beyond the free allotment, so watch the bill on busy projects.
* **`admin_user` must exist.** It defaults to `admin`, so `admin@<domain>` must be a real user before the first apply. It gets `admin_roles` on the organization and is an owner of every group.
* **Provider settings come from the caller.** The module has no `provider` block of its own (since 2.0.0); everything, including the Cloud Identity groups, uses your `google` provider. With user credentials, the Cloud Identity API needs a quota project: set `billing_project` and `user_project_override = true`, or impersonate a service account (its own project is then the quota project). In a brand-new organization no such project exists yet, so either apply once with `groups = {}`, or create the quota project first.
* **Groups and folders:** each key in `groups` is the group's email before `@<domain>`, and `roles` may be left out. In `folders`, a principal can use `DOMAIN` as a placeholder for `domain`, for example `group:gcp-devops@DOMAIN`.
* **The defaults create a lot.** `groups` defaults to a set of `gcp-*` groups (each owned by `admin_user`) and `projects` to shared VPC host, logging and monitoring projects in a `Common` folder. Set `groups`, `folders` and `projects` explicitly; with `folders = {}`, also set `projects = {}` or give each project no `parent_folder`.
* **Project IAM is left alone by default.** Each entry in `projects` takes an optional `iam_policy`, passed to the [project module](https://registry.terraform.io/modules/altissimo-hq/project/google). `null` (the default) leaves the project's IAM policy alone; a map, even `{}`, replaces every binding on the project.
* **Upgrading from 2.x:** 2.x created `projects` with an authoritative, empty IAM policy. On 3.0.0, each of those projects plans to **destroy** `google_project_iam_policy`. **Don't apply that plan:** destroying it sets an empty IAM policy on the project, which removes every binding and locks out anyone without organization-level access. Before the first 3.0.0 apply, either set `iam_policy = {}` on each project to keep today's behavior, or, to stop managing it and leave the live policy as it is, run `terraform state rm 'module.<name>.module.project["<key>"].google_project_iam_policy.project[0]'` for each project. The Terraform project (`create_terraform_project`) keeps its authoritative policy and plans no IAM change.
* **`create_terraform_project = true`** creates a `<project_prefix>-terraform` project with a `terraform` service account (owning every group and granted `roles/storage.objectAdmin` on the project) and a hardened state bucket (`uniform_bucket_level_access = true`, `public_access_prevention = "enforced"`, versioning enabled, retaining the last 10 noncurrent versions; location defaults to `US` via `terraform_state_bucket_location`). No service account key is created; use service account impersonation instead.
* **Impersonating the `terraform` service account:** `roles/iam.serviceAccountTokenCreator` on the Terraform project is granted to `admin_user` plus `terraform_impersonators` (when `null`, `group:gcp-organization-admins@<domain>` is included automatically if `"gcp-organization-admins"` is in `groups`; set `terraform_impersonators = []` to allow only `admin_user`).
  * **Local runs:** run the first bootstrap apply with your user credentials (ADC), then configure `impersonate_service_account = "terraform@<project_prefix>-terraform.iam.gserviceaccount.com"` in your `google` provider (or export `GOOGLE_IMPERSONATE_SERVICE_ACCOUNT`) and point your `backend "gcs"` block at the `terraform_state_bucket` output.
  * **CI runs:** prefer Workload Identity Federation and add the CI workload principal (for example `principalSet://iam.googleapis.com/projects/...`) to `terraform_impersonators`.
* **Upgrading from 3.x (v4.0.0):**
  * Applying `v4.0.0` with `create_terraform_project = true` **destroys** `google_service_account_key.terraform`, `google_secret_manager_secret.terraform_sa_key`, and its secret version, and disables `secretmanager.googleapis.com` on the Terraform project. Migrate anything reading `terraform-sa-key` to service account impersonation (or Workload Identity Federation) **before** applying.
  * The state bucket is updated in place to enable `uniform_bucket_level_access`, `public_access_prevention = "enforced"`, versioning, and a 10-version noncurrent lifecycle rule.
  * `group:gcp-organization-admins@<domain>` is granted `roles/iam.serviceAccountTokenCreator` on the Terraform project by default when `"gcp-organization-admins"` is in `groups` (set `terraform_impersonators = []` to keep only `admin_user`), and the `terraform` service account is granted `roles/storage.objectAdmin` on the Terraform project.
  * Configs with `create_terraform_project = false` plan **no changes**.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | >= 6.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_folders"></a> [folders](#module\_folders) | altissimo-hq/folders/google | ~> 1.1 |
| <a name="module_project"></a> [project](#module\_project) | altissimo-hq/project/google | ~> 2.0 |
| <a name="module_terraform"></a> [terraform](#module\_terraform) | altissimo-hq/project/google | ~> 2.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [google_cloud_identity_group.groups](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/cloud_identity_group) | resource |
| [google_cloud_identity_group_membership.admin](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/cloud_identity_group_membership) | resource |
| [google_cloud_identity_group_membership.terraform](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/cloud_identity_group_membership) | resource |
| [google_organization_iam_policy.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/organization_iam_policy) | resource |
| [google_storage_bucket.terraform](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket) | resource |
| [google_iam_policy.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/iam_policy) | data source |
| [google_organization.org](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/organization) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_admin_roles"></a> [admin\_roles](#input\_admin\_roles) | IAM Roles to assign to the admin user in the organization (list) | `list(string)` | <pre>[<br/>  "roles/owner",<br/>  "roles/resourcemanager.organizationAdmin"<br/>]</pre> | no |
| <a name="input_admin_user"></a> [admin\_user](#input\_admin\_user) | Admin user name, without the domain (e.g. admin for admin@example.com); the user must already exist. It gets admin\_roles on the organization and owns every group. | `string` | `"admin"` | no |
| <a name="input_billing_account"></a> [billing\_account](#input\_billing\_account) | Billing Account ID | `string` | n/a | yes |
| <a name="input_create_terraform_project"></a> [create\_terraform\_project](#input\_create\_terraform\_project) | Create Terraform Project | `bool` | `false` | no |
| <a name="input_domain"></a> [domain](#input\_domain) | Cloud Identity or Google Workspace Domain Name (e.g. example.com) | `string` | n/a | yes |
| <a name="input_domain_roles"></a> [domain\_roles](#input\_domain\_roles) | IAM Roles to assign to every user in the organization (list) | `list(string)` | <pre>[<br/>  "roles/billing.creator",<br/>  "roles/resourcemanager.projectCreator"<br/>]</pre> | no |
| <a name="input_folders"></a> [folders](#input\_folders) | Top-level folders to create: each maps a principal (e.g. group:gcp-devops@DOMAIN, where DOMAIN is replaced with var.domain) to its roles on the folder. | `map(map(list(string)))` | n/a | yes |
| <a name="input_groups"></a> [groups](#input\_groups) | Cloud Identity groups to create, keyed by the part of the email before @domain, with their organization-level IAM roles (roles may be left out). | <pre>map(object({<br/>    display_name = optional(string)<br/>    description  = optional(string)<br/>    roles        = optional(list(string))<br/>  }))</pre> | <pre>{<br/>  "gcp-billing-admins": {<br/>    "description": "Billing administrators are responsible for setting up billing accounts and monitoring their usage",<br/>    "roles": [<br/>      "roles/billing.admin",<br/>      "roles/billing.creator",<br/>      "roles/resourcemanager.organizationViewer"<br/>    ]<br/>  },<br/>  "gcp-developers": {<br/>    "description": "Developers are responsible for designing, coding, and testing applications",<br/>    "roles": []<br/>  },<br/>  "gcp-devops": {<br/>    "description": "DevOps practitioners create or manage end-to-end pipelines that support continuous integration and delivery, monitoring, and system provisioning",<br/>    "roles": [<br/>      "roles/resourcemanager.folderViewer"<br/>    ]<br/>  },<br/>  "gcp-logging-admins": {<br/>    "description": "Logging administrators have access to all features of Logging",<br/>    "roles": [<br/>      "roles/logging.admin"<br/>    ]<br/>  },<br/>  "gcp-logging-viewers": {<br/>    "description": "Logging viewers have read-only access to a specific subset of logs ingested into Logging",<br/>    "roles": []<br/>  },<br/>  "gcp-monitoring-admins": {<br/>    "description": "Monitoring administrators have access to use and configure all features of Cloud Monitoring",<br/>    "roles": [<br/>      "roles/monitoring.admin"<br/>    ]<br/>  },<br/>  "gcp-network-admins": {<br/>    "description": "Network administrators are responsible for creating networks, subnets, firewall rules, and network devices such as cloud routers, Cloud VPN instances, and load balancers",<br/>    "roles": [<br/>      "roles/compute.networkAdmin",<br/>      "roles/compute.securityAdmin",<br/>      "roles/compute.xpnAdmin",<br/>      "roles/resourcemanager.folderViewer"<br/>    ]<br/>  },<br/>  "gcp-organization-admins": {<br/>    "description": "Organization administrators have access to administer all resources belonging to the organization",<br/>    "roles": [<br/>      "roles/billing.user",<br/>      "roles/cloudsupport.admin",<br/>      "roles/iam.organizationRoleAdmin",<br/>      "roles/orgpolicy.policyAdmin",<br/>      "roles/resourcemanager.folderAdmin",<br/>      "roles/resourcemanager.organizationAdmin",<br/>      "roles/resourcemanager.projectCreator",<br/>      "roles/securitycenter.admin"<br/>    ]<br/>  },<br/>  "gcp-security-admins": {<br/>    "description": "Security administrators are responsible for establishing and managing security policies for the entire organization, including access management and organization constraint policies",<br/>    "roles": [<br/>      "roles/bigquery.dataViewer",<br/>      "roles/compute.viewer",<br/>      "roles/container.viewer",<br/>      "roles/iam.organizationRoleViewer",<br/>      "roles/iam.securityReviewer",<br/>      "roles/logging.configWriter",<br/>      "roles/logging.privateLogViewer",<br/>      "roles/orgpolicy.policyAdmin",<br/>      "roles/orgpolicy.policyViewer",<br/>      "roles/resourcemanager.folderIamAdmin",<br/>      "roles/securitycenter.admin"<br/>    ]<br/>  }<br/>}</pre> | no |
| <a name="input_labels"></a> [labels](#input\_labels) | Labels to apply to all resources | `map(string)` | <pre>{<br/>  "created-by": "terraform-google-organization"<br/>}</pre> | no |
| <a name="input_project_name_prefix"></a> [project\_name\_prefix](#input\_project\_name\_prefix) | Project Display Name prefix (e.g. 'Company Name') | `string` | `null` | no |
| <a name="input_project_prefix"></a> [project\_prefix](#input\_project\_prefix) | Project ID prefix (e.g. 'company-name') | `string` | n/a | yes |
| <a name="input_projects"></a> [projects](#input\_projects) | Projects to create, keyed by name. parent\_folder is a key of folders (null puts the<br/>project under the organization). iam\_policy is passed to the project module: null (the<br/>default) leaves the project's IAM policy alone; a map, even {}, makes it authoritative. | <pre>map(object({<br/>    parent_folder = optional(string)<br/>    iam_policy    = optional(map(list(string)))<br/>  }))</pre> | <pre>{<br/>  "logging": {<br/>    "parent_folder": "Common"<br/>  },<br/>  "monitoring-dev": {<br/>    "parent_folder": "Common"<br/>  },<br/>  "monitoring-nonprod": {<br/>    "parent_folder": "Common"<br/>  },<br/>  "monitoring-prod": {<br/>    "parent_folder": "Common"<br/>  },<br/>  "vpc-host-dev": {<br/>    "parent_folder": "Common"<br/>  },<br/>  "vpc-host-nonprod": {<br/>    "parent_folder": "Common"<br/>  },<br/>  "vpc-host-prod": {<br/>    "parent_folder": "Common"<br/>  }<br/>}</pre> | no |
| <a name="input_terraform_impersonators"></a> [terraform\_impersonators](#input\_terraform\_impersonators) | IAM principals granted roles/iam.serviceAccountTokenCreator on the Terraform project (in addition to admin\_user). When null (the default), group:gcp-organization-admins@<domain> is included automatically if "gcp-organization-admins" is in var.groups. Set to [] to allow only admin\_user. | `list(string)` | `null` | no |
| <a name="input_terraform_state_bucket_location"></a> [terraform\_state\_bucket\_location](#input\_terraform\_state\_bucket\_location) | Location for the Terraform state bucket when create\_terraform\_project is true (e.g. "US", "EU", or a region like "us-central1"). | `string` | `"US"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_folders"></a> [folders](#output\_folders) | Top-level folders, keyed by name (map of folder objects) |
| <a name="output_groups"></a> [groups](#output\_groups) | Cloud Identity groups, keyed by name (map of objects with id and email) |
| <a name="output_iam_policy_bindings"></a> [iam\_policy\_bindings](#output\_iam\_policy\_bindings) | IAM policy bindings for the organization. |
| <a name="output_org"></a> [org](#output\_org) | Google Organization Resource |
| <a name="output_projects"></a> [projects](#output\_projects) | Shared projects, keyed by name (map of objects with project\_id, number and name) |
| <a name="output_terraform_project"></a> [terraform\_project](#output\_terraform\_project) | Terraform Project Module |
| <a name="output_terraform_state_bucket"></a> [terraform\_state\_bucket](#output\_terraform\_state\_bucket) | Name of the Terraform state bucket, or null when create\_terraform\_project is false |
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
