output "org" {
  description = "Google Organization data source object."
  value       = data.google_organization.org
}

output "org_id" {
  description = "Numeric Google Cloud organization ID."
  value       = local.org_id
}

output "org_name" {
  description = "Full resource name of the organization (`organizations/<org_id>`)."
  value       = local.org_name
}

output "directory_customer_id" {
  description = "Cloud Identity / Google Workspace customer ID for the organization."
  value       = local.directory_customer_id
}

output "domain" {
  description = "Domain name of the organization."
  value       = data.google_organization.org.domain
}

output "iam_policy_etag" {
  description = "ETag of the authoritative organization IAM policy, or null when iam_policy is unmanaged."
  value       = var.iam_policy == null ? null : google_organization_iam_policy.org[0].etag
}

output "iam_policy_bindings" {
  description = "Resolved authoritative organization IAM bindings (empty map when iam_policy is null)."
  value       = local.iam_policy_bindings
}

output "folders" {
  description = "Top-level google_folder resources, keyed by folder key."
  value       = google_folder.folders
}

output "subfolders" {
  description = "Second-level google_folder resources, keyed by `<parent>/<child>`."
  value       = google_folder.subfolders
}

output "folder_ids" {
  description = "Flat map of all top-level (`<name>`) and second-level (`<parent>/<child>`) folder resource names (`folders/<id>`)."
  value       = local.all_folder_names
}

output "tag_keys" {
  description = "Organization tag key resources, keyed by short_name."
  value = {
    for k, v in google_tags_tag_key.keys : k => {
      id              = v.id
      name            = v.name
      namespaced_name = v.namespaced_name
      short_name      = v.short_name
    }
  }
}

output "tag_values" {
  description = "Organization tag value resources, keyed by `<tag_key>/<value_key>`."
  value = {
    for k, v in google_tags_tag_value.values : k => {
      id              = v.id
      name            = v.name
      namespaced_name = v.namespaced_name
      short_name      = v.short_name
      parent          = v.parent
    }
  }
}

output "tag_value_ids" {
  description = "Flat map of `<tag_key>/<value_key>` to tag value ID (`tagValues/<id>`)."
  value = {
    for k, v in google_tags_tag_value.values : k => v.id
  }
}

output "log_sinks" {
  description = "Organization log sinks, keyed by sink name (including writer_identity for granting destination IAM)."
  value = {
    for k, v in google_logging_organization_sink.sinks : k => {
      id              = v.id
      destination     = v.destination
      writer_identity = v.writer_identity
    }
  }
}

output "metadata_export_object" {
  description = "GCS object path (`gs://<bucket>/<name>`) of the exported metadata JSON, or null when metadata_export is null."
  value       = var.metadata_export == null ? null : "gs://${google_storage_bucket_object.metadata[0].bucket}/${google_storage_bucket_object.metadata[0].name}"
}
