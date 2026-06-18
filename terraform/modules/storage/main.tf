data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "client-vpn-conf-files" {
    bucket        = "client-vpn-conf-files-${data.aws_caller_identity.current.account_id}"
    force_destroy = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "default" {
    bucket = aws_s3_bucket.client-vpn-conf-files.id

    rule {
        apply_server_side_encryption_by_default {
            sse_algorithm = "AES256"
        }
    }
}

resource "aws_s3_bucket_public_access_block" "default" {
    bucket = aws_s3_bucket.client-vpn-conf-files.id

    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
}

output "bucket_id" {
    value = aws_s3_bucket.client-vpn-conf-files.id
}

output "bucket_arn" {
    value = aws_s3_bucket.client-vpn-conf-files.arn
}

output "bucket_name" {
    value = aws_s3_bucket.client-vpn-conf-files.bucket
}
