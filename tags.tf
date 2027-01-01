resource "google_tags_tag_key" "keys" {
  for_each = var.tags

  parent       = local.org_name
  short_name   = each.key
  description  = each.value.description
  purpose      = each.value.purpose
  purpose_data = each.value.purpose_data

  lifecycle {
    precondition {
      condition     = each.value.iam_policy == null || length(each.value.iam_members) == 0
      error_message = "Tag key \"${each.key}\" cannot specify both iam_policy and iam_members."
    }
  }

  depends_on = [
    google_organization_iam_policy.org,
    google_organization_iam_member.org,
  ]
}

data "google_iam_policy" "tag_keys" {
  for_each = local.tag_key_iam_policies

  dynamic "binding" {
    for_each = each.value
    content {
      role    = binding.key
      members = binding.value
    }
  }
}

resource "google_tags_tag_key_iam_policy" "keys" {
  for_each = local.tag_key_iam_policies

  tag_key     = google_tags_tag_key.keys[each.key].id
  policy_data = data.google_iam_policy.tag_keys[each.key].policy_data
}

resource "google_tags_tag_key_iam_member" "keys" {
  for_each = local.tag_key_iam_members

  tag_key = google_tags_tag_key.keys[each.value.key_name].id
  role    = each.value.role
  member  = each.value.member
}

resource "google_tags_tag_value" "values" {
  for_each = local.tag_values

  parent      = google_tags_tag_key.keys[each.value.key_name].id
  short_name  = each.value.short_name
  description = each.value.description

  lifecycle {
    precondition {
      condition     = each.value.iam_policy == null || length(each.value.iam_members) == 0
      error_message = "Tag value \"${each.key}\" cannot specify both iam_policy and iam_members."
    }
  }
}

data "google_iam_policy" "tag_values" {
  for_each = local.tag_value_iam_policies

  dynamic "binding" {
    for_each = each.value
    content {
      role    = binding.key
      members = binding.value
    }
  }
}

resource "google_tags_tag_value_iam_policy" "values" {
  for_each = local.tag_value_iam_policies

  tag_value   = google_tags_tag_value.values[each.key].id
  policy_data = data.google_iam_policy.tag_values[each.key].policy_data
}

resource "google_tags_tag_value_iam_member" "values" {
  for_each = local.tag_value_iam_members

  tag_value = google_tags_tag_value.values[each.value.value_key].id
  role      = each.value.role
  member    = each.value.member
}
