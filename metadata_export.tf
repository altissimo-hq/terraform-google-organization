resource "google_storage_bucket_object" "metadata" {
  count = var.metadata_export == null ? 0 : 1

  bucket       = var.metadata_export.bucket
  name         = var.metadata_export.object_name
  content      = nonsensitive(jsonencode(merge(local.metadata, var.metadata_export.extra_data)))
  content_type = "application/json"
}
