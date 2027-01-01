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

  assert {
    condition     = output.metadata_export_object == null
    error_message = "Expected metadata_export_object to be null when metadata_export is null."
  }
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

run "folders_subfolders_and_folder_iam" {
  command = plan

  variables {
    domain                     = "example.com"
    folder_deletion_protection = true
    folders = {
      Core = {}
      Non-Production = {
        iam_policy = {
          "roles/compute.admin" = ["group:gcp-developers@DOMAIN"]
          "roles/viewer"        = []
        }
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
        children = {
          Shared = {
            display_name = "Production Shared"
            iam_policy = {
              "roles/compute.admin" = ["group:gcp-devops@DOMAIN"]
            }
          }
        }
      }
    }
  }

  assert {
    condition     = length(google_folder.folders) == 3
    error_message = "Expected 3 top-level folders."
  }

  assert {
    condition     = length(google_folder.subfolders) == 2
    error_message = "Expected 2 second-level subfolders."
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
    condition     = length(google_folder_iam_policy.folders) == 1
    error_message = "Expected authoritative IAM policy only on Non-Production folder."
  }

  assert {
    condition     = length(google_folder_iam_member.folders) == 1
    error_message = "Expected 1 additive IAM member on Production folder."
  }

  assert {
    condition     = length(google_folder_iam_policy.subfolders) == 1
    error_message = "Expected authoritative IAM policy on Production/Shared subfolder."
  }

  assert {
    condition     = length(output.folder_ids) == 5
    error_message = "Expected folder_ids to include all 3 top-level folders and 2 subfolders."
  }
}

run "org_policies_shorthand_rules_overrides_and_placeholders" {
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
    condition     = length(google_org_policy_policy.org) == 7
    error_message = "Expected 7 org-level policies (overrides-only entry omitted at org level)."
  }

  assert {
    condition     = length(google_org_policy_policy.overrides) == 4
    error_message = "Expected 4 override policies."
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
    condition     = google_org_policy_policy.overrides["iam.disableServiceAccountKeyCreation|projects/example-gam"].parent == "projects/example-gam"
    error_message = "Expected project override parent to be projects/example-gam."
  }

  assert {
    condition     = google_org_policy_policy.overrides["iam.allowedPolicyMemberDomains|folder:Production/Shared"].parent == "folders/111111111111"
    error_message = "Expected folder:<key> override to resolve to module-created folder name."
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

run "essential_contacts_session_controls_tags_sinks_and_metadata_export" {
  command = apply

  variables {
    domain = "example.com"
    folders = {
      Development = {}
      Production  = {}
    }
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
    tags = {
      environment = {
        description = "Environment designation for projects"
        values = {
          development = {
            short_name  = "Development"
            description = "Development environment"
          }
          production = {
            description = "Production environment"
          }
        }
      }
    }
    log_sinks = {
      org-audit-sink = {
        destination = "logging.googleapis.com/projects/example-logging/locations/us-central1/buckets/org-logs"
        exclusions = [
          {
            name   = "drop-debug"
            filter = "severity = DEBUG"
          }
        ]
      }
    }
    metadata_export = {
      bucket = "example-terraform-data"
      extra_data = {
        billing_account = "012345-6789AB-CDEF01"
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
    condition     = length(google_tags_tag_key.keys) == 1 && length(google_tags_tag_value.values) == 2
    error_message = "Expected 1 tag key and 2 tag values."
  }

  assert {
    condition     = google_tags_tag_value.values["environment/development"].short_name == "Development"
    error_message = "Expected explicit tag value short_name to override map key."
  }

  assert {
    condition     = google_tags_tag_value.values["environment/production"].short_name == "production"
    error_message = "Expected omitted tag value short_name to default to map key."
  }

  assert {
    condition     = google_logging_organization_sink.sinks["org-audit-sink"].include_children == true
    error_message = "Expected log sink include_children to default to true."
  }

  assert {
    condition     = output.metadata_export_object == "gs://example-terraform-data/org.json"
    error_message = "Expected metadata_export_object output to match gs://<bucket>/<object_name>."
  }

  assert {
    condition     = jsondecode(google_storage_bucket_object.metadata[0].content).organization_id == "123456789012" && jsondecode(google_storage_bucket_object.metadata[0].content).billing_account == "012345-6789AB-CDEF01"
    error_message = "Expected exported metadata JSON to include organization_id and extra_data."
  }
}
