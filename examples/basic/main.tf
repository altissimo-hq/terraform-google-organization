# Minimal example: authoritative org IAM, essential contacts, and session controls.
provider "google" {
  billing_project       = "example-terraform"
  user_project_override = true
}

module "organization" {
  source = "../.."

  domain = "example.com"

  iam_policy = {
    "roles/accesscontextmanager.gcpAccessAdmin" = [
      "user:admin@DOMAIN",
    ]
    "roles/billing.creator" = [
      "domain:DOMAIN",
    ]
    "roles/orgpolicy.policyAdmin" = [
      "user:admin@DOMAIN",
    ]
    "roles/resourcemanager.organizationAdmin" = [
      "user:admin@DOMAIN",
    ]
    "roles/resourcemanager.projectCreator" = [
      "domain:DOMAIN",
    ]
  }

  essential_contacts = {
    "admin@DOMAIN" = {}
  }

  session_control_bindings = {
    "gcp-session-exempt@DOMAIN" = {}
  }
}
