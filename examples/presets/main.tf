# Presets example: compose the data-only modules/presets baseline with the root module.
provider "google" {
  billing_project       = "example-terraform"
  user_project_override = true
}

module "presets" {
  source = "../../modules/presets"

  allowed_contact_domains = ["@DOMAIN", "@partner.example"]

  exclude_gcp_groups = [
    "gcp-logging-admins",
    "gcp-monitoring-admins",
  ]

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
  source = "../.."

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
