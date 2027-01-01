locals {
  org_id                = data.google_organization.org.org_id
  org_name              = data.google_organization.org.name
  directory_customer_id = data.google_organization.org.directory_customer_id
  domain                = var.domain != null ? var.domain : data.google_organization.org.domain

  # Authoritative org IAM bindings: substitute DOMAIN and ORG_ID placeholders
  # and filter out memberless roles to avoid never-converging Google IAM diffs.
  iam_policy_bindings = var.iam_policy == null ? {} : {
    for role, members in var.iam_policy : role => [
      for member in members :
      strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
    ]
    if length(members) > 0
  }

  # Additive org IAM members (flattened for for_each).
  iam_member_bindings = merge([
    for role, members in var.iam_members : {
      for member in members :
      "${role}|${strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)}" => {
        role   = role
        member = strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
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
        strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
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
        "${key}|${role}|${strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)}" => {
          folder_key = key
          role       = role
          member     = strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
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
        tag_bindings        = child_cfg.tag_bindings
      }
    }
  ]...)

  subfolder_iam_policies = {
    for key, cfg in local.subfolders : key => {
      for role, members in cfg.iam_policy : role => [
        for member in members :
        strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
      ]
      if length(members) > 0
    }
    if cfg.iam_policy != null
  }

  subfolder_iam_members = merge([
    for key, cfg in local.subfolders : merge([
      for role, members in cfg.iam_members : {
        for member in members :
        "${key}|${role}|${strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)}" => {
          subfolder_key = key
          role          = role
          member        = strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
        }
      }
    ]...)
  ]...)

  # Map of every folder and subfolder key to its resource name ("folders/<id>")
  # and numeric folder ID.
  all_folder_names = merge(
    { for k, f in google_folder.folders : k => f.name },
    { for k, f in google_folder.subfolders : k => f.name },
  )

  all_folder_numbers = merge(
    { for k, f in google_folder.folders : k => f.folder_id },
    { for k, f in google_folder.subfolders : k => f.folder_id },
  )

  # Folder and subfolder tag bindings flattened for for_each.
  folder_tag_bindings = merge(
    merge([
      for folder_key, cfg in var.folders : {
        for tv in cfg.tag_bindings :
        "${folder_key}|${tv}" => {
          folder_key = folder_key
          is_sub     = false
          tag_value  = tv
        }
      }
    ]...),
    merge([
      for subfolder_key, cfg in local.subfolders : {
        for tv in cfg.tag_bindings :
        "${subfolder_key}|${tv}" => {
          folder_key = subfolder_key
          is_sub     = true
          tag_value  = tv
        }
      }
    ]...),
  )

  # Normalize org-level org_policies into live spec and optional dry_run_spec.
  # Entries that only declare overrides (no live spec and no dry_run) are omitted.
  org_level_policies = {
    for constraint, policy in var.org_policies : constraint => {
      spec = (
        policy.rules != null || policy.reset != null || policy.enforce != null || policy.allow_all != null || policy.deny_all != null || policy.allowed_values != null || policy.denied_values != null || policy.parameters != null
        ? {
          reset = policy.reset
          rules = policy.rules != null ? policy.rules : (
            policy.enforce != null || policy.allow_all != null || policy.deny_all != null || policy.allowed_values != null || policy.denied_values != null || policy.parameters != null
            ? [{
              enforce        = policy.enforce
              allow_all      = policy.allow_all
              deny_all       = policy.deny_all
              allowed_values = policy.allowed_values
              denied_values  = policy.denied_values
              parameters     = policy.parameters
              condition      = null
            }]
            : []
          )
        }
        : null
      )
      dry_run_spec = policy.dry_run != null ? {
        reset = policy.dry_run.reset
        rules = policy.dry_run.rules != null ? policy.dry_run.rules : (
          policy.dry_run.enforce != null || policy.dry_run.allow_all != null || policy.dry_run.deny_all != null || policy.dry_run.allowed_values != null || policy.dry_run.denied_values != null || policy.dry_run.parameters != null
          ? [{
            enforce        = policy.dry_run.enforce
            allow_all      = policy.dry_run.allow_all
            deny_all       = policy.dry_run.deny_all
            allowed_values = policy.dry_run.allowed_values
            denied_values  = policy.dry_run.denied_values
            parameters     = policy.dry_run.parameters
            condition      = null
          }]
          : []
        )
      } : null
    }
    if policy.rules != null || policy.reset != null || policy.enforce != null || policy.allow_all != null || policy.deny_all != null || policy.allowed_values != null || policy.denied_values != null || policy.parameters != null || policy.dry_run != null
  }

  # Flatten per-project and per-folder org policy overrides.
  org_policy_overrides = merge([
    for constraint, policy in var.org_policies : {
      for target, override in policy.overrides :
      "${constraint}|${target}" => {
        constraint = constraint
        target     = target
        spec = (
          override.rules != null || override.reset != null || override.inherit_from_parent != null || override.enforce != null || override.allow_all != null || override.deny_all != null || override.allowed_values != null || override.denied_values != null || override.parameters != null
          ? {
            inherit_from_parent = override.inherit_from_parent
            reset               = override.reset
            rules = override.rules != null ? override.rules : (
              override.enforce != null || override.allow_all != null || override.deny_all != null || override.allowed_values != null || override.denied_values != null || override.parameters != null
              ? [{
                enforce        = override.enforce
                allow_all      = override.allow_all
                deny_all       = override.deny_all
                allowed_values = override.allowed_values
                denied_values  = override.denied_values
                parameters     = override.parameters
                condition      = null
              }]
              : []
            )
          }
          : null
        )
        dry_run_spec = override.dry_run != null ? {
          inherit_from_parent = override.dry_run.inherit_from_parent
          reset               = override.dry_run.reset
          rules = override.dry_run.rules != null ? override.dry_run.rules : (
            override.dry_run.enforce != null || override.dry_run.allow_all != null || override.dry_run.deny_all != null || override.dry_run.allowed_values != null || override.dry_run.denied_values != null || override.dry_run.parameters != null
            ? [{
              enforce        = override.dry_run.enforce
              allow_all      = override.dry_run.allow_all
              deny_all       = override.dry_run.deny_all
              allowed_values = override.dry_run.allowed_values
              denied_values  = override.dry_run.denied_values
              parameters     = override.dry_run.parameters
              condition      = null
            }]
            : []
          )
        } : null
      }
    }
  ]...)

  # Essential contacts with DOMAIN placeholder substituted.
  essential_contacts = {
    for email, cfg in var.essential_contacts :
    (strcontains(email, "DOMAIN") ? replace(email, "DOMAIN", local.domain) : email) => cfg
  }

  # Session control bindings with DOMAIN placeholder substituted.
  session_control_bindings = {
    for group_email, cfg in var.session_control_bindings :
    (strcontains(group_email, "DOMAIN") ? replace(group_email, "DOMAIN", local.domain) : group_email) => cfg
  }

  # Tag key IAM (authoritative and additive).
  tag_key_iam_policies = {
    for key_name, key_cfg in var.tags : key_name => {
      for role, members in key_cfg.iam_policy : role => [
        for member in members :
        strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
      ]
      if length(members) > 0
    }
    if key_cfg.iam_policy != null
  }

  tag_key_iam_members = merge([
    for key_name, key_cfg in var.tags : merge([
      for role, members in key_cfg.iam_members : {
        for member in members :
        "${key_name}|${role}|${strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)}" => {
          key_name = key_name
          role     = role
          member   = strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
        }
      }
    ]...)
  ]...)

  # Flatten tag values keyed by "<tag_key>/<value_key>".
  tag_values = merge([
    for key_name, key_cfg in var.tags : {
      for value_key, value_cfg in key_cfg.values :
      "${key_name}/${value_key}" => {
        key_name    = key_name
        short_name  = coalesce(value_cfg.short_name, value_key)
        description = value_cfg.description
        iam_policy  = value_cfg.iam_policy
        iam_members = value_cfg.iam_members
      }
    }
  ]...)

  tag_value_iam_policies = {
    for full_key, cfg in local.tag_values : full_key => {
      for role, members in cfg.iam_policy : role => [
        for member in members :
        strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
      ]
      if length(members) > 0
    }
    if cfg.iam_policy != null
  }

  tag_value_iam_members = merge([
    for full_key, cfg in local.tag_values : merge([
      for role, members in cfg.iam_members : {
        for member in members :
        "${full_key}|${role}|${strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)}" => {
          value_key = full_key
          role      = role
          member    = strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
        }
      }
    ]...)
  ]...)
}
