# The run results bucket is a standalone stack, infra/service/s3/orcavault-run-results
# (decision 0009). Each run writes an event to runs/<run_id>/event.json, and dbt's
# run_results.json and manifest.json under v1/ and state/.

data "aws_s3_bucket" "results" {
  bucket = "${local.name_prefix}-results-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.region}-an"
}

# Applied 2026-12-17: these blocks dropped the bucket from this state, without destroying it,
# when it moved to infra/service/s3/orcavault-run-results (decision 0009). Kept for the record.
# Do not uncomment: they would conflict with a resource of the same name added here later.
#
# removed {
#   from = aws_s3_bucket.results
#   lifecycle {
#     destroy = false
#   }
# }
#
# removed {
#   from = aws_s3_bucket_server_side_encryption_configuration.results
#   lifecycle {
#     destroy = false
#   }
# }
#
# removed {
#   from = aws_s3_bucket_public_access_block.results
#   lifecycle {
#     destroy = false
#   }
# }
#
# removed {
#   from = aws_s3_bucket_lifecycle_configuration.results
#   lifecycle {
#     destroy = false
#   }
# }
#
# removed {
#   from = aws_s3_bucket_policy.results
#   lifecycle {
#     destroy = false
#   }
# }
