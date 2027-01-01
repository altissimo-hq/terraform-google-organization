# Top-level folders directly under the organization.
resource "google_folder" "folders" {
  for_each = var.folders

  display_name        = coalesce(each.value.display_name, each.key)
  parent              = local.org_name
  deletion_protection = coalesce(each.value.deletion_protection, var.folder_deletion_protection)

  lifecycle {
    precondition {
      condition     = each.value.iam_policy == null || length(each.value.iam_members) == 0
      error_message = "Folder \"${each.key}\" cannot specify both iam_policy and iam_members."
    }
  }

  depends_on = [
    google_organization_iam_policy.org,
    google_organization_iam_member.org,
  ]
}

data "google_iam_policy" "folders" {
  for_each = local.folder_iam_policies

  dynamic "binding" {
    for_each = each.value
    content {
      role    = binding.key
      members = binding.value
    }
  }
}

resource "google_folder_iam_policy" "folders" {
  for_each = local.folder_iam_policies

  folder      = google_folder.folders[each.key].name
  policy_data = data.google_iam_policy.folders[each.key].policy_data
}

resource "google_folder_iam_member" "folders" {
  for_each = local.folder_iam_members

  folder = google_folder.folders[each.value.folder_key].name
  role   = each.value.role
  member = each.value.member
}

# Second-level (child) folders nested under top-level folders.
resource "google_folder" "subfolders" {
  for_each = local.subfolders

  display_name        = each.value.display_name
  parent              = google_folder.folders[each.value.parent_key].name
  deletion_protection = each.value.deletion_protection

  lifecycle {
    precondition {
      condition     = each.value.iam_policy == null || length(each.value.iam_members) == 0
      error_message = "Subfolder \"${each.key}\" cannot specify both iam_policy and iam_members."
    }
  }
}

data "google_iam_policy" "subfolders" {
  for_each = local.subfolder_iam_policies

  dynamic "binding" {
    for_each = each.value
    content {
      role    = binding.key
      members = binding.value
    }
  }
}

resource "google_folder_iam_policy" "subfolders" {
  for_each = local.subfolder_iam_policies

  folder      = google_folder.subfolders[each.key].name
  policy_data = data.google_iam_policy.subfolders[each.key].policy_data
}

resource "google_folder_iam_member" "subfolders" {
  for_each = local.subfolder_iam_members

  folder = google_folder.subfolders[each.value.subfolder_key].name
  role   = each.value.role
  member = each.value.member
}

# Resource Manager tag bindings on folders and subfolders.
resource "google_tags_tag_binding" "folders" {
  for_each = local.folder_tag_bindings

  parent = "//cloudresourcemanager.googleapis.com/${each.value.is_sub ? google_folder.subfolders[each.value.folder_key].name : google_folder.folders[each.value.folder_key].name}"
  tag_value = startswith(each.value.tag_value, "tag:") ? lookup(
    { for k, v in google_tags_tag_value.values : k => v.id },
    trimprefix(each.value.tag_value, "tag:"),
    "",
  ) : each.value.tag_value

  lifecycle {
    precondition {
      condition     = !startswith(each.value.tag_value, "tag:") || contains(keys(local.tag_values), trimprefix(each.value.tag_value, "tag:"))
      error_message = "Folder \"${each.value.folder_key}\" tag_binding \"${each.value.tag_value}\" references a tag value not defined in var.tags."
    }
  }
}
