locals {
  org_id                = data.google_organization.org.org_id
  org_name              = data.google_organization.org.name
  directory_customer_id = data.google_organization.org.directory_customer_id

  # Authoritative org IAM bindings: substitute DOMAIN and ORG_ID placeholders
  # and filter out memberless roles to avoid never-converging Google IAM diffs.
  iam_policy_bindings = var.iam_policy == null ? {} : {
    for role, members in var.iam_policy : role => [
      for member in members :
      replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)
    ]
    if length(members) > 0
  }

  # Additive org IAM members (flattened for for_each).
  iam_member_bindings = merge([
    for role, members in var.iam_members : {
      for member in members :
      "${role}|${replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)}" => {
        role   = role
        member = replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)
      }
    }
  ]...)

  # Standalone audit configs used only when iam_policy is null (when iam_policy
  # is set, audit_configs are embedded inside data.google_iam_policy.org).
  standalone_audit_configs = var.iam_policy == null ? {
    for cfg in var.audit_configs : cfg.service => cfg
  } : {}

  # Top-level folder authoritative IAM policies (only when iam_policy != null).
  folder_iam_policies = {
    for key, cfg in var.folders : key => {
      for role, members in cfg.iam_policy : role => [
        for member in members :
        replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)
      ]
      if length(members) > 0
    }
    if cfg.iam_policy != null
  }

  # Top-level folder additive IAM members.
  folder_iam_members = merge([
    for key, cfg in var.folders : merge([
      for role, members in cfg.iam_members : {
        for member in members :
        "${key}|${role}|${replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)}" => {
          folder_key = key
          role       = role
          member     = replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)
        }
      }
    ]...)
  ]...)

  # Second-level (child) folders, flattened with "<parent>/<child>" keys so
  # sibling folders can share display names (e.g. Production/Shared and
  # Non-Production/Shared).
  subfolders = merge([
    for parent_key, parent_cfg in var.folders : {
      for child_key, child_cfg in parent_cfg.children :
      "${parent_key}/${child_key}" => {
        parent_key          = parent_key
        display_name        = coalesce(child_cfg.display_name, child_key)
        deletion_protection = coalesce(child_cfg.deletion_protection, var.folder_deletion_protection)
        iam_policy          = child_cfg.iam_policy
        iam_members         = child_cfg.iam_members
      }
    }
  ]...)

  subfolder_iam_policies = {
    for key, cfg in local.subfolders : key => {
      for role, members in cfg.iam_policy : role => [
        for member in members :
        replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)
      ]
      if length(members) > 0
    }
    if cfg.iam_policy != null
  }

  subfolder_iam_members = merge([
    for key, cfg in local.subfolders : merge([
      for role, members in cfg.iam_members : {
        for member in members :
        "${key}|${role}|${replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)}" => {
          subfolder_key = key
          role          = role
          member        = replace(replace(member, "DOMAIN", var.domain), "ORG_ID", local.org_id)
        }
      }
    ]...)
  ]...)

  # Map of every folder and subfolder key to its resource name ("folders/<id>").
  all_folder_names = merge(
    { for k, f in google_folder.folders : k => f.name },
    { for k, f in google_folder.subfolders : k => f.name },
  )

  # Normalize org-level org_policies into a consistent spec structure.
  # Entries that only declare overrides (all org-level fields null) are omitted.
  org_level_policies = {
    for constraint, policy in var.org_policies : constraint => {
      reset = policy.reset
      rules = policy.rules != null ? policy.rules : (
        policy.enforce != null || policy.allow_all != null || policy.deny_all != null || policy.allowed_values != null || policy.denied_values != null
        ? [{
          enforce        = policy.enforce
          allow_all      = policy.allow_all
          deny_all       = policy.deny_all
          allowed_values = policy.allowed_values
          denied_values  = policy.denied_values
          condition      = null
        }]
        : []
      )
    }
    if policy.rules != null || policy.reset != null || policy.enforce != null || policy.allow_all != null || policy.deny_all != null || policy.allowed_values != null || policy.denied_values != null
  }

  # Flatten per-project and per-folder org policy overrides.
  org_policy_overrides = merge([
    for constraint, policy in var.org_policies : {
      for target, override in policy.overrides :
      "${constraint}|${target}" => {
        constraint          = constraint
        target              = target
        inherit_from_parent = override.inherit_from_parent
        reset               = override.reset
        rules = override.rules != null ? override.rules : (
          override.enforce != null || override.allow_all != null || override.deny_all != null || override.allowed_values != null || override.denied_values != null
          ? [{
            enforce        = override.enforce
            allow_all      = override.allow_all
            deny_all       = override.deny_all
            allowed_values = override.allowed_values
            denied_values  = override.denied_values
            condition      = null
          }]
          : []
        )
      }
    }
  ]...)

  # Essential contacts with DOMAIN placeholder substituted.
  essential_contacts = {
    for email, cfg in var.essential_contacts :
    replace(email, "DOMAIN", var.domain) => cfg
  }

  # Session control bindings with DOMAIN placeholder substituted.
  session_control_bindings = {
    for group_email, cfg in var.session_control_bindings :
    replace(group_email, "DOMAIN", var.domain) => cfg
  }

  # Flatten tag values keyed by "<tag_key>/<value_key>".
  tag_values = merge([
    for key_name, key_cfg in var.tags : {
      for value_key, value_cfg in key_cfg.values :
      "${key_name}/${value_key}" => {
        key_name    = key_name
        short_name  = coalesce(value_cfg.short_name, value_key)
        description = value_cfg.description
      }
    }
  ]...)

  # Metadata JSON payload written when metadata_export is configured.
  metadata = {
    organization_id       = local.org_id
    directory_customer_id = local.directory_customer_id
    domain                = var.domain
    folders               = local.all_folder_names
    tags = {
      for key, tv in google_tags_tag_value.values : key => tv.id
    }
  }
}
