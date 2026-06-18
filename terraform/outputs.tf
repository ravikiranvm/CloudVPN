output "client_conf_bucket_name" {
    value = module.storage.bucket_name
}

output "client_conf_bucket_arn" {
    value = module.storage.bucket_arn
}

output "vpn_public_ip" {
    value = module.compute.ec2_public_ip
}
