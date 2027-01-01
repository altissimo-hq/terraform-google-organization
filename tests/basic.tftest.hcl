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

  mock_resource "google_folder" {
    defaults = {
      id        = "folders/111111111111"
      name      = "folders/111111111111"
      folder_id = "111111111111"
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

  mock_resource "google_logging_organization_sink" {
    defaults = {
      id              = "organizations/123456789012/sinks/org-audit-sink"
      writer_identity = "serviceAccount:o123456789012-123456@gcp-sa-logging.iam.gserviceaccount.com"
    }
  }
}

run "minimal_domain_only_creates_no_resources" {
  command = plan

  variables {
    domain = "example.com"
  }

  assert {
    condition     = output.org_id == "123456789012"
    error_message = "Expected org_id output to match mocked organization."
  }

  assert {
    condition     = output.iam_policy_etag == null
    error_message = "Expected iam_policy_etag to be null when iam_policy is unmanaged."
  }

  assert {
    condition     = length(google_organization_iam_policy.org) == 0
    error_message = "Expected no google_organization_iam_policy when iam_policy is null."
  }

  assert {
    condition     = length(google_organization_iam_member.org) == 0
    error_message = "Expected no google_organization_iam_member when iam_members is empty."
  }

  assert {
    condition     = length(google_organization_iam_audit_config.org) == 0
    error_message = "Expected no standalone audit configs when audit_configs is empty."
  }

  assert {
    condition     = length(google_folder.folders) == 0
    error_message = "Expected no folders by default."
  }

  assert {
    condition     = length(google_org_policy_policy.org) == 0
    error_message = "Expected no org policies by default."
  }

  assert {
    condition     = length(google_essential_contacts_contact.contacts) == 0
    error_message = "Expected no essential contacts by default."
  }

  assert {
    condition     = length(data.google_cloud_identity_group_lookup.session_controls) == 0
    error_message = "Expected no Cloud Identity group lookups when session_control_bindings is empty."
  }
}

run "org_id_lookup_alternative" {
  command = plan

  variables {
    org_id = "123456789012"
    essential_contacts = {
      "ops@example.com" = {}
    }
  }

  assert {
    condition     = output.org_id == "123456789012"
    error_message = "Expected org_id lookup to return mocked organization."
  }

  assert {
    condition     = length(google_essential_contacts_contact.contacts) == 1
    error_message = "Expected literal email essential contact to plan cleanly under org_id lookup."
  }
}

run "domain_and_org_id_mutually_exclusive" {
  command = plan

  variables {
    domain = "example.com"
    org_id = "123456789012"
  }

  expect_failures = [
    data.google_organization.org,
  ]
}

run "neither_domain_nor_org_id_fails" {
  command = plan

  variables {}

  expect_failures = [
    data.google_organization.org,
  ]
}

run "authoritative_iam_placeholders_filtering_and_audit_configs" {
  command = plan

  variables {
    domain = "example.com"
    iam_policy = {
      "roles/resourcemanager.organizationAdmin" = [
        "group:gcp-organization-admins@DOMAIN",
        "user:admin@external.example",
      ]
      "roles/cloudfunctions.serviceAgent" = [
        "serviceAccount:service-org-ORG_ID@security-center-api.iam.gserviceaccount.com",
      ]
      "roles/viewer" = []
    }
    audit_configs = [
      {
        service          = "allServices"
        log_types        = ["ADMIN_READ", "DATA_READ", "DATA_WRITE"]
        exempted_members = ["serviceAccount:bot@DOMAIN"]
      }
    ]
  }

  assert {
    condition     = length(google_organization_iam_policy.org) == 1
    error_message = "Expected authoritative google_organization_iam_policy to be planned."
  }

  assert {
    condition     = length(google_organization_iam_audit_config.org) == 0
    error_message = "Expected no standalone audit config when iam_policy is authoritative."
  }

  assert {
    condition     = !contains(keys(output.iam_policy_bindings), "roles/viewer")
    error_message = "Expected empty-member role to be filtered out of iam_policy_bindings."
  }

  assert {
    condition     = contains(output.iam_policy_bindings["roles/resourcemanager.organizationAdmin"], "group:gcp-organization-admins@example.com")
    error_message = "Expected DOMAIN placeholder to be substituted in iam_policy."
  }

  assert {
    condition     = contains(output.iam_policy_bindings["roles/cloudfunctions.serviceAgent"], "serviceAccount:service-org-123456789012@security-center-api.iam.gserviceaccount.com")
    error_message = "Expected ORG_ID placeholder to be substituted in iam_policy."
  }
}

run "authoritative_iam_rejects_missing_org_admin_lockout" {
  command = plan

  variables {
    domain     = "example.com"
    iam_policy = {}
  }

  expect_failures = [
    google_organization_iam_policy.org,
  ]
}

run "authoritative_iam_rejects_empty_org_admin_member_list" {
  command = plan

  variables {
    domain = "example.com"
    iam_policy = {
      "roles/resourcemanager.organizationAdmin" = []
    }
  }

  expect_failures = [
    google_organization_iam_policy.org,
  ]
}

run "authoritative_iam_allows_empty_org_admin_with_escape_hatch" {
  command = plan

  variables {
    domain                = "example.com"
    allow_empty_org_admin = true
    iam_policy = {
      "roles/owner" = ["user:admin@DOMAIN"]
    }
  }

  assert {
    condition     = length(google_organization_iam_policy.org) == 1
    error_message = "Expected escape hatch allow_empty_org_admin = true to permit iam_policy."
  }
}

run "additive_iam_members_and_standalone_audit_configs" {
  command = plan

  variables {
    domain = "example.com"
    iam_members = {
      "roles/resourcemanager.organizationAdmin" = [
        "user:admin@DOMAIN",
      ]
      "roles/cloudfunctions.serviceAgent" = [
        "serviceAccount:service-org-ORG_ID@security-center-api.iam.gserviceaccount.com",
      ]
    }
    audit_configs = [
      {
        service   = "allServices"
        log_types = ["ADMIN_READ"]
      }
    ]
  }

  assert {
    condition     = length(google_organization_iam_policy.org) == 0
    error_message = "Expected no authoritative iam_policy when only iam_members is set."
  }

  assert {
    condition     = length(google_organization_iam_member.org) == 2
    error_message = "Expected 2 additive google_organization_iam_member resources."
  }

  assert {
    condition     = length(google_organization_iam_audit_config.org) == 1
    error_message = "Expected standalone google_organization_iam_audit_config when iam_policy is null."
  }
}

run "iam_policy_and_iam_members_are_mutually_exclusive" {
  command = plan

  variables {
    domain = "example.com"
    iam_policy = {
      "roles/resourcemanager.organizationAdmin" = ["user:admin@DOMAIN"]
    }
    iam_members = {
      "roles/viewer" = ["user:viewer@DOMAIN"]
    }
  }

  expect_failures = [
    data.google_organization.org,
  ]
}

run "folders_subfolders_iam_and_tag_bindings" {
  command = apply

  variables {
    domain                     = "example.com"
    folder_deletion_protection = true
    tags = {
      environment = {
        description = "Environment tag"
        iam_members = {
          "roles/resourcemanager.tagUser" = ["group:gcp-devops@DOMAIN"]
        }
        values = {
          development = { description = "Dev" }
          production = {
            description = "Prod"
            iam_policy = {
              "roles/resourcemanager.tagUser" = ["group:gcp-devops@DOMAIN"]
            }
          }
        }
      }
    }
    folders = {
      Core = {}
      Non-Production = {
        iam_policy = {
          "roles/compute.admin" = ["group:gcp-developers@DOMAIN"]
          "roles/viewer"        = []
        }
        tag_bindings = ["tag:environment/development"]
        children = {
          Shared = {
            deletion_protection = false
          }
        }
      }
      Production = {
        iam_members = {
          "roles/compute.viewer" = ["group:gcp-devops@DOMAIN"]
        }
        tag_bindings = ["tag:environment/production", "tagValues/999999999999"]
        children = {
          Shared = {
            display_name = "Production Shared"
            iam_policy = {
              "roles/compute.admin" = ["group:gcp-devops@DOMAIN"]
            }
            tag_bindings = ["tag:environment/production"]
          }
        }
      }
    }
  }

  assert {
    condition     = length(output.folders) == 3 && length(output.subfolders) == 2
    error_message = "Expected 3 top-level folders and 2 subfolders."
  }

  assert {
    condition     = output.folder_numbers["Production"] == "111111111111" && output.folder_numbers["Production/Shared"] == "111111111111"
    error_message = "Expected folder_numbers to expose numeric folder IDs for folders and subfolders."
  }

  assert {
    condition     = google_folder.subfolders["Non-Production/Shared"].display_name == "Shared"
    error_message = "Expected subfolder display_name to default to child key."
  }

  assert {
    condition     = google_folder.subfolders["Non-Production/Shared"].deletion_protection == false
    error_message = "Expected per-subfolder deletion_protection override to take effect."
  }

  assert {
    condition     = google_folder.subfolders["Production/Shared"].display_name == "Production Shared"
    error_message = "Expected explicit subfolder display_name to be honored."
  }

  assert {
    condition     = length(google_folder_iam_policy.folders) == 1 && length(google_folder_iam_member.folders) == 1 && length(google_folder_iam_policy.subfolders) == 1
    error_message = "Expected folder and subfolder IAM resources to match configuration."
  }

  assert {
    condition     = length(google_tags_tag_key_iam_member.keys) == 1 && length(google_tags_tag_value_iam_policy.values) == 1
    error_message = "Expected tag key additive IAM and tag value authoritative IAM."
  }

  assert {
    condition     = length(google_tags_tag_binding.folders) == 4
    error_message = "Expected 4 folder/subfolder tag bindings."
  }

  assert {
    condition     = google_tags_tag_binding.folders["Production|tag:environment/production"].parent == "//cloudresourcemanager.googleapis.com/folders/111111111111" && google_tags_tag_binding.folders["Production|tag:environment/production"].tag_value == "tagValues/333333333333"
    error_message = "Expected folder tag binding parent and resolved tag: reference to match."
  }
}

run "folder_iam_policy_and_iam_members_mutually_exclusive" {
  command = plan

  variables {
    domain = "example.com"
    folders = {
      Production = {
        iam_policy  = { "roles/viewer" = ["user:a@DOMAIN"] }
        iam_members = { "roles/editor" = ["user:b@DOMAIN"] }
      }
    }
  }

  expect_failures = [
    google_folder.folders,
  ]
}

run "subfolder_iam_policy_and_iam_members_mutually_exclusive" {
  command = plan

  variables {
    domain = "example.com"
    folders = {
      Production = {
        children = {
          Shared = {
            iam_policy  = { "roles/viewer" = ["user:a@DOMAIN"] }
            iam_members = { "roles/editor" = ["user:b@DOMAIN"] }
          }
        }
      }
    }
  }

  expect_failures = [
    google_folder.subfolders,
  ]
}

run "folder_tag_binding_typo_fails_precondition" {
  command = plan

  variables {
    domain = "example.com"
    folders = {
      Production = {
        tag_bindings = ["tag:environment/nonexistent"]
      }
    }
  }

  expect_failures = [
    google_tags_tag_binding.folders,
  ]
}

run "org_policies_shorthand_dry_run_parameters_overrides_and_placeholders" {
  command = apply

  variables {
    domain = "example.com"
    folders = {
      Production = {
        children = {
          Shared = {}
        }
      }
    }
    org_policies = {
      "compute.requireOsLogin" = {
        enforce = true
      }
      "iam.managed.disableServiceAccountApiKeyCreation" = {
        enforce = false
      }
      "sql.restrictPublicIp" = {
        dry_run = {
          enforce = true
        }
      }
      "iam.managed.allowedPolicyMembers" = {
        enforce    = true
        parameters = jsonencode({ allowedMembers = ["domain:example.com"] })
      }
      "compute.vmExternalIpAccess" = {
        deny_all = true
      }
      "iam.disableServiceAccountKeyCreation" = {
        enforce = true
        overrides = {
          "projects/example-gam" = {
            enforce = false
          }
        }
      }
      "iam.allowedPolicyMemberDomains" = {
        allowed_values = ["is:CUSTOMER_ID", "is:C99999999"]
        overrides = {
          "projects/example-dev" = {
            allow_all = true
          }
          "folder:Production/Shared" = {
            allowed_values = ["is:CUSTOMER_ID"]
            dry_run = {
              deny_all = true
            }
          }
        }
      }
      "essentialcontacts.allowedContactDomains" = {
        allowed_values = ["@DOMAIN"]
      }
      "resourcemanager.allowedImportSources" = {
        allowed_values = ["under:organizations/ORG_ID"]
      }
      "compute.restrictSharedVpcSubnetworks" = {
        overrides = {
          "folders/999999999999" = {
            reset = true
          }
        }
      }
    }
  }

  assert {
    condition     = length(google_org_policy_policy.org) == 9
    error_message = "Expected 9 org-level policies (including dry-run-only sql.restrictPublicIp; overrides-only omitted)."
  }

  assert {
    condition     = length(google_org_policy_policy.overrides) == 4
    error_message = "Expected 4 override policies."
  }

  assert {
    condition     = length(google_org_policy_policy.org["sql.restrictPublicIp"].spec) == 0 && one(one(google_org_policy_policy.org["sql.restrictPublicIp"].dry_run_spec).rules).enforce == "TRUE"
    error_message = "Expected dry-run-only policy to omit spec and set dry_run_spec enforce = TRUE."
  }

  assert {
    condition     = one(one(google_org_policy_policy.org["iam.managed.allowedPolicyMembers"].spec).rules).parameters != null
    error_message = "Expected parameters to be passed to org policy rule."
  }

  assert {
    condition     = one(one(google_org_policy_policy.org["compute.requireOsLogin"].spec).rules).enforce == "TRUE"
    error_message = "Expected compute.requireOsLogin to set enforce = TRUE."
  }

  assert {
    condition     = one(one(google_org_policy_policy.org["iam.managed.disableServiceAccountApiKeyCreation"].spec).rules).enforce == "FALSE"
    error_message = "Expected boolean enforce = false to map to FALSE."
  }

  assert {
    condition     = contains(one(one(one(google_org_policy_policy.org["iam.allowedPolicyMemberDomains"].spec).rules).values).allowed_values, "is:C01234567")
    error_message = "Expected CUSTOMER_ID placeholder to be substituted in org policy values."
  }

  assert {
    condition     = contains(one(one(one(google_org_policy_policy.org["essentialcontacts.allowedContactDomains"].spec).rules).values).allowed_values, "@example.com")
    error_message = "Expected DOMAIN placeholder to be substituted in org policy values."
  }

  assert {
    condition     = contains(one(one(one(google_org_policy_policy.org["resourcemanager.allowedImportSources"].spec).rules).values).allowed_values, "under:organizations/123456789012")
    error_message = "Expected ORG_ID placeholder to be substituted in org policy values."
  }

  assert {
    condition     = google_org_policy_policy.overrides["iam.allowedPolicyMemberDomains|folder:Production/Shared"].parent == "folders/111111111111"
    error_message = "Expected folder:<key> override to resolve to module-created folder name."
  }

  assert {
    condition     = one(one(google_org_policy_policy.overrides["iam.allowedPolicyMemberDomains|folder:Production/Shared"].dry_run_spec).rules).deny_all == "TRUE"
    error_message = "Expected override dry_run_spec to set deny_all = TRUE."
  }
}

run "org_policies_rejects_constraints_prefix" {
  command = plan

  variables {
    domain = "example.com"
    org_policies = {
      "constraints/compute.requireOsLogin" = {
        enforce = true
      }
    }
  }

  expect_failures = [
    var.org_policies,
  ]
}

run "org_policies_rejects_mixing_rules_and_shorthand" {
  command = plan

  variables {
    domain = "example.com"
    org_policies = {
      "compute.requireOsLogin" = {
        enforce = true
        rules = [
          { enforce = true }
        ]
      }
    }
  }

  expect_failures = [
    var.org_policies,
  ]
}

run "org_policies_rejects_allow_all_false" {
  command = plan

  variables {
    domain = "example.com"
    org_policies = {
      "iam.allowedPolicyMemberDomains" = {
        allow_all = false
      }
    }
  }

  expect_failures = [
    var.org_policies,
  ]
}

run "org_policies_rejects_enforce_with_allowed_values" {
  command = plan

  variables {
    domain = "example.com"
    org_policies = {
      "iam.allowedPolicyMemberDomains" = {
        enforce        = true
        allowed_values = ["is:CUSTOMER_ID"]
      }
    }
  }

  expect_failures = [
    var.org_policies,
  ]
}

run "org_policies_rejects_reset_with_enforce" {
  command = plan

  variables {
    domain = "example.com"
    org_policies = {
      "compute.requireOsLogin" = {
        reset   = true
        enforce = true
      }
    }
  }

  expect_failures = [
    var.org_policies,
  ]
}

run "org_policies_folder_override_typo_fails_precondition" {
  command = plan

  variables {
    domain = "example.com"
    org_policies = {
      "iam.allowedPolicyMemberDomains" = {
        overrides = {
          "folder:DoesNotExist" = {
            allow_all = true
          }
        }
      }
    }
  }

  expect_failures = [
    google_org_policy_policy.overrides,
  ]
}

run "essential_contacts_session_controls_and_log_sinks" {
  command = apply

  variables {
    domain = "example.com"
    essential_contacts = {
      "ops@DOMAIN" = {}
      "security@partner.test" = {
        language_tag                        = "en"
        notification_category_subscriptions = ["SECURITY", "TECHNICAL"]
      }
    }
    session_control_bindings = {
      "gcp-session-exempt@DOMAIN" = {}
      "gcp-developers@DOMAIN" = {
        applications           = ["Cloud Console"]
        session_length         = "43200s"
        session_length_enabled = true
        session_reauth_method  = "PASSWORD"
      }
    }
    log_sinks = {
      org-bq-sink = {
        destination        = "bigquery.googleapis.com/projects/example-logging/datasets/org_audit"
        intercept_children = true
        bigquery_options = {
          use_partitioned_tables = true
        }
        exclusions = [
          {
            name   = "drop-debug"
            filter = "severity = DEBUG"
          }
        ]
      }
    }
  }

  assert {
    condition     = google_essential_contacts_contact.contacts["ops@example.com"].language_tag == "en-US"
    error_message = "Expected DOMAIN substitution and default en-US language_tag on essential contact."
  }

  assert {
    condition     = google_access_context_manager_gcp_user_access_binding.session_controls["gcp-session-exempt@example.com"].group_key == "0123456789abcdef"
    error_message = "Expected groups/ prefix to be trimmed from session control group_key."
  }

  assert {
    condition     = length(google_access_context_manager_gcp_user_access_binding.session_controls["gcp-session-exempt@example.com"].scoped_access_settings) == 2
    error_message = "Expected default session control binding to scope both Google Cloud SDK and Cloud Console."
  }

  assert {
    condition     = google_logging_organization_sink.sinks["org-bq-sink"].include_children == true && google_logging_organization_sink.sinks["org-bq-sink"].intercept_children == true && one(google_logging_organization_sink.sinks["org-bq-sink"].bigquery_options).use_partitioned_tables == true
    error_message = "Expected log sink bigquery_options and intercept_children to be set."
  }
}
