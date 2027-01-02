mock_provider "google" {
  mock_data "google_organization" {
    defaults = {
      org_id                = "123456789012"
      name                  = "organizations/123456789012"
      directory_customer_id = "C01234567"
      domain                = "example.com"
    }
  }

  mock_data "google_iam_policy" {
    defaults = {
      policy_data = "{\"bindings\":[]}"
    }
  }

  mock_data "google_cloud_identity_group_lookup" {
    defaults = {
      name = "groups/0123456789abcdef"
    }
  }

  mock_resource "google_organization_iam_policy" {
    defaults = {
      etag = "BwMockEtag=="
    }
  }

  mock_resource "google_tags_tag_key" {
    defaults = {
      id              = "tagKeys/222222222222"
      name            = "222222222222"
      namespaced_name = "123456789012/environment"
    }
  }

  mock_resource "google_tags_tag_value" {
    defaults = {
      id              = "tagValues/333333333333"
      name            = "333333333333"
      namespaced_name = "123456789012/environment/development"
    }
  }
}

run "presets_defaults" {
  command = plan

  module {
    source = "./modules/presets"
  }

  assert {
    condition     = length(output.org_policies_baseline) == 15
    error_message = "Expected 15 default baseline org policies (14 core + essentialcontacts.allowedContactDomains)."
  }

  assert {
    condition     = !contains(keys(output.org_policies_baseline), "iam.allowedPolicyMemberDomains")
    error_message = "Expected iam.allowedPolicyMemberDomains to be omitted when allowed_policy_member_domains is empty."
  }

  assert {
    condition     = length(output.org_policies_strict) == 3
    error_message = "Expected 3 strict org policies."
  }

  assert {
    condition     = contains(output.iam_policy_gcp_groups["roles/resourcemanager.organizationAdmin"], "group:gcp-organization-admins@DOMAIN")
    error_message = "Expected gcp-organization-admins@DOMAIN in default iam_policy_gcp_groups."
  }

  assert {
    condition     = contains(output.iam_policy_gcp_groups["roles/resourcemanager.projectCreator"], "domain:DOMAIN")
    error_message = "Expected domain:DOMAIN in projectCreator by default."
  }

  assert {
    condition     = length(output.audit_configs_all_services[0].log_types) == 3 && output.audit_configs_admin_read[0].log_types == ["ADMIN_READ"]
    error_message = "Expected audit_configs_all_services and audit_configs_admin_read outputs."
  }

  assert {
    condition     = contains(keys(output.tags_environment.environment.values), "production")
    error_message = "Expected environment tag preset to include production."
  }

  assert {
    condition     = contains(keys(output.session_control_exempt), "gcp-session-exempt@DOMAIN")
    error_message = "Expected session_control_exempt preset to key gcp-session-exempt@DOMAIN."
  }
}

run "presets_customized_with_overrides_exclusions_and_iam_union" {
  command = plan

  module {
    source = "./modules/presets"
  }

  variables {
    allowed_contact_domains        = ["@DOMAIN", "@partner.example"]
    allowed_policy_member_domains  = ["is:CUSTOMER_ID"]
    exclude_org_policies           = ["sql.restrictAuthorizedNetworks", "compute.vmExternalIpAccess"]
    exclude_gcp_groups             = ["gcp-logging-admins", "gcp-monitoring-admins"]
    include_domain_project_creator = false

    org_policy_overrides = {
      "iam.disableServiceAccountKeyCreation" = {
        "projects/example-gam" = { enforce = false }
      }
    }

    extra_iam_policy = {
      "roles/resourcemanager.organizationAdmin" = [
        "user:admin@DOMAIN",
        "group:gcp-organization-admins@DOMAIN",
      ]
      "roles/owner" = [
        "user:admin@DOMAIN",
      ]
    }
  }

  assert {
    condition     = length(output.org_policies_baseline) == 15
    error_message = "Expected 15 baseline policies (15 default + allowedPolicyMemberDomains - sql.restrictAuthorizedNetworks)."
  }

  assert {
    condition     = length(output.org_policies_strict) == 2
    error_message = "Expected 2 strict policies after excluding compute.vmExternalIpAccess."
  }

  assert {
    condition     = contains(keys(output.org_policies_baseline["iam.disableServiceAccountKeyCreation"].overrides), "projects/example-gam")
    error_message = "Expected org_policy_overrides to attach onto iam.disableServiceAccountKeyCreation."
  }

  assert {
    condition     = contains(keys(output.org_policies_baseline_dry_run["iam.disableServiceAccountKeyCreation"].overrides), "projects/example-gam")
    error_message = "Expected org_policy_overrides to attach onto dry-run baseline as well."
  }

  assert {
    condition     = length(output.iam_policy_gcp_groups["roles/resourcemanager.organizationAdmin"]) == 2
    error_message = "Expected extra_iam_policy to union-merge and deduplicate organizationAdmin members."
  }

  assert {
    condition     = !contains(keys(output.iam_policy_gcp_groups), "roles/logging.admin") && !contains(keys(output.iam_policy_gcp_groups), "roles/monitoring.admin")
    error_message = "Expected excluded gcp-* groups to be omitted."
  }

  assert {
    condition     = !contains(output.iam_policy_gcp_groups["roles/resourcemanager.projectCreator"], "domain:DOMAIN")
    error_message = "Expected domain:DOMAIN to be omitted when include_domain_project_creator is false."
  }
}

run "root_module_integrates_presets_live_and_strict_dry_run" {
  command = plan

  variables {
    domain                   = "example.com"
    iam_policy               = run.presets_customized_with_overrides_exclusions_and_iam_union.iam_policy_gcp_groups
    audit_configs            = run.presets_customized_with_overrides_exclusions_and_iam_union.audit_configs_all_services
    org_policies             = merge(run.presets_customized_with_overrides_exclusions_and_iam_union.org_policies_baseline, run.presets_customized_with_overrides_exclusions_and_iam_union.org_policies_strict_dry_run)
    tags                     = run.presets_customized_with_overrides_exclusions_and_iam_union.tags_environment
    session_control_bindings = run.presets_customized_with_overrides_exclusions_and_iam_union.session_control_exempt
    essential_contacts = {
      "ops@DOMAIN" = {}
    }
  }

  assert {
    condition     = length(google_org_policy_policy.org) == 17
    error_message = "Expected 15 live baseline policies + 2 strict dry-run policies."
  }

  assert {
    condition     = length(google_org_policy_policy.overrides) == 1
    error_message = "Expected 1 project override from presets."
  }

  assert {
    condition     = length(google_organization_iam_policy.org) == 1
    error_message = "Expected authoritative org IAM policy to pass lockout guard and plan cleanly."
  }
}

run "root_module_integrates_baseline_dry_run" {
  command = plan

  variables {
    domain       = "example.com"
    org_policies = run.presets_defaults.org_policies_baseline_dry_run
  }

  assert {
    condition     = length(google_org_policy_policy.org) == 15
    error_message = "Expected all 15 dry-run baseline org policies to plan cleanly."
  }
}
