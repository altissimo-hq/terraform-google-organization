# Full example: IAM + audit logs, nested folders, org policies with overrides,
# essential contacts, session controls, environment tags, log sink, and org.json export.
provider "google" {
  billing_project       = "example-terraform"
  user_project_override = true
}

module "organization" {
  source = "../.."

  domain = "example.com"

  iam_policy = {
    "roles/accesscontextmanager.gcpAccessAdmin" = [
      "serviceAccount:terraform@example-terraform.iam.gserviceaccount.com",
    ]
    "roles/billing.creator" = [
      "domain:DOMAIN",
    ]
    "roles/cloudfunctions.serviceAgent" = [
      "serviceAccount:service-org-ORG_ID@security-center-api.iam.gserviceaccount.com",
    ]
    "roles/resourcemanager.organizationAdmin" = [
      "group:gcp-organization-admins@DOMAIN",
    ]
    "roles/resourcemanager.projectCreator" = [
      "domain:DOMAIN",
    ]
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
      iam_policy = {
        "roles/compute.admin" = ["group:gcp-developers@DOMAIN"]
      }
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
    "storage.publicAccessPrevention"     = { enforce = true }
    "storage.uniformBucketLevelAccess"   = { enforce = true }
    "iam.disableServiceAccountKeyCreation" = {
      enforce = true
      overrides = {
        "projects/example-gam" = { enforce = false }
      }
    }
    "iam.allowedPolicyMemberDomains" = {
      allowed_values = ["is:CUSTOMER_ID"]
      overrides = {
        "projects/example-public-web" = { allow_all = true }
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
        staging     = { description = "Staging environment" }
        production  = { description = "Production environment" }
      }
    }
  }

  log_sinks = {
    org-audit-sink = {
      destination = "logging.googleapis.com/projects/example-logging/locations/us-central1/buckets/org-logs"
    }
  }

  metadata_export = {
    bucket = "example-terraform-data"
  }
}
