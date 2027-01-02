locals {
  excluded_policies = toset(var.exclude_org_policies)
  excluded_groups   = toset(var.exclude_gcp_groups)

  # Enterprise-foundation baseline org policies (generally safe across modern GCP orgs).
  baseline_policies_raw = merge(
    {
      "compute.disableNestedVirtualization"                = { enforce = true }
      "compute.disableVpcExternalIpv6"                     = { enforce = true }
      "compute.requireOsLogin"                             = { enforce = true }
      "compute.restrictProtocolForwardingCreationForTypes" = { allowed_values = ["INTERNAL"] }
      "compute.restrictXpnProjectLienRemoval"              = { enforce = true }
      "compute.setNewProjectDefaultToZonalDNSOnly"         = { enforce = true }
      "compute.skipDefaultNetworkCreation"                 = { enforce = true }
      "iam.automaticIamGrantsForDefaultServiceAccounts"    = { enforce = true }
      "iam.disableServiceAccountKeyCreation"               = { enforce = true }
      "iam.disableServiceAccountKeyUpload"                 = { enforce = true }
      "iam.serviceAccountKeyExposureResponse"              = { allowed_values = ["DISABLE_KEY"] }
      "sql.restrictAuthorizedNetworks"                     = { enforce = true }
      "storage.publicAccessPrevention"                     = { enforce = true }
      "storage.uniformBucketLevelAccess"                   = { enforce = true }
    },
    length(var.allowed_contact_domains) > 0 ? {
      "essentialcontacts.allowedContactDomains" = {
        allowed_values = var.allowed_contact_domains
      }
    } : {},
    length(var.allowed_policy_member_domains) > 0 ? {
      "iam.allowedPolicyMemberDomains" = {
        allowed_values = var.allowed_policy_member_domains
      }
    } : {},
  )

  # Stricter policies often adopted after verifying existing workloads or via dry_run first.
  strict_policies_raw = {
    "compute.disableSerialPortAccess" = { enforce = true }
    "compute.vmExternalIpAccess"      = { deny_all = true }
    "sql.restrictPublicIp"            = { enforce = true }
  }

  org_policies_baseline = {
    for k, v in local.baseline_policies_raw : k => merge(
      v,
      contains(keys(var.org_policy_overrides), k) ? { overrides = var.org_policy_overrides[k] } : {},
    )
    if !contains(local.excluded_policies, k)
  }

  org_policies_baseline_dry_run = {
    for k, v in local.baseline_policies_raw : k => merge(
      { dry_run = v },
      contains(keys(var.org_policy_overrides), k) ? {
        overrides = {
          for target, ov in var.org_policy_overrides[k] : target => {
            dry_run = ov
          }
        }
      } : {},
    )
    if !contains(local.excluded_policies, k)
  }

  org_policies_strict = {
    for k, v in local.strict_policies_raw : k => merge(
      v,
      contains(keys(var.org_policy_overrides), k) ? { overrides = var.org_policy_overrides[k] } : {},
    )
    if !contains(local.excluded_policies, k)
  }

  org_policies_strict_dry_run = {
    for k, v in local.strict_policies_raw : k => merge(
      { dry_run = v },
      contains(keys(var.org_policy_overrides), k) ? {
        overrides = {
          for target, ov in var.org_policy_overrides[k] : target => {
            dry_run = ov
          }
        }
      } : {},
    )
    if !contains(local.excluded_policies, k)
  }

  # Standard Google Cloud enterprise foundation gcp-* group -> org roles map.
  gcp_group_roles = {
    "gcp-organization-admins" = [
      "roles/billing.user",
      "roles/cloudsupport.admin",
      "roles/iam.organizationRoleAdmin",
      "roles/orgpolicy.policyAdmin",
      "roles/resourcemanager.folderAdmin",
      "roles/resourcemanager.organizationAdmin",
      "roles/resourcemanager.projectCreator",
      "roles/securitycenter.admin",
    ]
    "gcp-billing-admins" = [
      "roles/billing.admin",
      "roles/billing.creator",
      "roles/resourcemanager.organizationViewer",
    ]
    "gcp-network-admins" = [
      "roles/compute.networkAdmin",
      "roles/compute.securityAdmin",
      "roles/compute.xpnAdmin",
      "roles/resourcemanager.folderViewer",
    ]
    "gcp-logging-admins" = [
      "roles/logging.admin",
    ]
    "gcp-monitoring-admins" = [
      "roles/monitoring.admin",
    ]
    "gcp-security-admins" = [
      "roles/bigquery.dataViewer",
      "roles/compute.viewer",
      "roles/container.viewer",
      "roles/iam.organizationRoleViewer",
      "roles/iam.securityReviewer",
      "roles/logging.configWriter",
      "roles/logging.privateLogViewer",
      "roles/orgpolicy.policyAdmin",
      "roles/orgpolicy.policyViewer",
      "roles/resourcemanager.folderIamAdmin",
      "roles/securitycenter.admin",
    ]
    "gcp-devops" = [
      "roles/resourcemanager.folderViewer",
    ]
  }

  base_principal_roles = merge(
    {
      for group, roles in local.gcp_group_roles :
      "group:${group}@DOMAIN" => roles
      if !contains(local.excluded_groups, group)
    },
    var.include_domain_project_creator ? {
      "domain:DOMAIN" = [
        "roles/billing.creator",
        "roles/resourcemanager.projectCreator",
      ]
    } : {},
  )

  base_iam_policy = transpose(local.base_principal_roles)
  all_iam_roles   = distinct(concat(keys(local.base_iam_policy), keys(var.extra_iam_policy)))

  iam_policy_gcp_groups = {
    for role in sort(local.all_iam_roles) : role => sort(distinct(concat(
      lookup(local.base_iam_policy, role, []),
      lookup(var.extra_iam_policy, role, []),
    )))
    if length(concat(lookup(local.base_iam_policy, role, []), lookup(var.extra_iam_policy, role, []))) > 0
  }
}
