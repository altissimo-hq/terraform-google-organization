mock_provider "google" {
  mock_data "google_organization" {
    defaults = {
      org_id                = "123456789012"
      name                  = "organizations/123456789012"
      directory_customer_id = "C01234567"
    }
  }

  mock_data "google_iam_policy" {
    defaults = {
      policy_data = "{\"bindings\":[]}"
    }
  }

  mock_resource "google_project" {
    defaults = {
      number = "987654321098"
    }
  }

  mock_resource "google_service_account" {
    defaults = {
      email  = "terraform@example-terraform.iam.gserviceaccount.com"
      member = "serviceAccount:terraform@example-terraform.iam.gserviceaccount.com"
    }
  }

  mock_resource "google_cloud_identity_group" {
    defaults = {
      id = "groups/0123456789abcdef"
    }
  }

  mock_resource "google_folder" {
    defaults = {
      id   = "folders/111111111111"
      name = "folders/111111111111"
    }
  }
}

run "minimal_without_terraform_project" {
  command = plan

  variables {
    billing_account = "012345-6789AB-CDEF01"
    domain          = "example.com"
    project_prefix  = "example"
    folders         = {}
    projects        = {}
    groups          = {}
  }

  assert {
    condition     = length(module.terraform) == 0
    error_message = "Expected no terraform project when create_terraform_project is false."
  }

  assert {
    condition     = length(google_storage_bucket.terraform) == 0
    error_message = "Expected no state bucket when create_terraform_project is false."
  }

  assert {
    condition     = output.terraform_state_bucket == null
    error_message = "Expected terraform_state_bucket output to be null when create_terraform_project is false."
  }
}

run "terraform_project_defaults_harden_bucket_and_include_org_admins" {
  command = plan

  variables {
    billing_account          = "012345-6789AB-CDEF01"
    domain                   = "example.com"
    project_prefix           = "example"
    create_terraform_project = true
    folders                  = {}
    projects                 = {}
  }

  assert {
    condition     = length(module.terraform) == 1
    error_message = "Expected terraform project to be created."
  }

  assert {
    condition     = google_storage_bucket.terraform[0].name == "example-terraform"
    error_message = "Expected state bucket name to be <project_prefix>-terraform."
  }

  assert {
    condition     = google_storage_bucket.terraform[0].location == "US"
    error_message = "Expected default state bucket location to be US."
  }

  assert {
    condition     = google_storage_bucket.terraform[0].uniform_bucket_level_access == true
    error_message = "Expected uniform_bucket_level_access to be enabled."
  }

  assert {
    condition     = google_storage_bucket.terraform[0].public_access_prevention == "enforced"
    error_message = "Expected public_access_prevention to be enforced."
  }

  assert {
    condition     = google_storage_bucket.terraform[0].versioning[0].enabled == true
    error_message = "Expected bucket versioning to be enabled."
  }

  assert {
    condition     = one(google_storage_bucket.terraform[0].lifecycle_rule[0].condition).num_newer_versions == 10
    error_message = "Expected lifecycle rule retaining 10 newer versions."
  }

  assert {
    condition     = !contains(keys(module.terraform[0].services), "secretmanager.googleapis.com")
    error_message = "Expected secretmanager.googleapis.com not to be enabled on the terraform project."
  }

  assert {
    condition     = contains(local.terraform_impersonators, "user:admin@example.com") && contains(local.terraform_impersonators, "group:gcp-organization-admins@example.com")
    error_message = "Expected default terraform_impersonators to include admin_user and gcp-organization-admins."
  }

  assert {
    condition     = output.terraform_state_bucket == "example-terraform"
    error_message = "Expected terraform_state_bucket output to match bucket name."
  }
}

run "terraform_project_without_org_admins_group_skips_missing_group" {
  command = plan

  variables {
    billing_account          = "012345-6789AB-CDEF01"
    domain                   = "example.com"
    project_prefix           = "example"
    create_terraform_project = true
    folders                  = {}
    projects                 = {}
    groups                   = {}
  }

  assert {
    condition     = local.terraform_impersonators == tolist(["user:admin@example.com"])
    error_message = "Expected only admin_user when gcp-organization-admins is not in groups."
  }
}

run "terraform_project_explicit_empty_impersonators_and_custom_location" {
  command = plan

  variables {
    billing_account                 = "012345-6789AB-CDEF01"
    domain                          = "example.com"
    project_prefix                  = "example"
    create_terraform_project        = true
    terraform_impersonators         = []
    terraform_state_bucket_location = "EU"
    folders                         = {}
    projects                        = {}
  }

  assert {
    condition     = local.terraform_impersonators == tolist(["user:admin@example.com"])
    error_message = "Expected explicit empty terraform_impersonators to opt out of gcp-organization-admins."
  }

  assert {
    condition     = google_storage_bucket.terraform[0].location == "EU"
    error_message = "Expected state bucket location to honor terraform_state_bucket_location."
  }
}

run "terraform_project_custom_impersonators" {
  command = plan

  variables {
    billing_account          = "012345-6789AB-CDEF01"
    domain                   = "example.com"
    project_prefix           = "example"
    create_terraform_project = true
    terraform_impersonators = [
      "group:platform-admins@example.com",
      "user:admin@example.com",
    ]
    folders  = {}
    projects = {}
  }

  assert {
    condition     = length(local.terraform_impersonators) == 2 && contains(local.terraform_impersonators, "group:platform-admins@example.com") && contains(local.terraform_impersonators, "user:admin@example.com")
    error_message = "Expected custom terraform_impersonators merged and deduplicated with admin_user."
  }
}
