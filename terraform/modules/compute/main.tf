
# Create EC2 instance to use Wireguard

data "aws_ami" "ubuntu" {
    most_recent = true
    owners      = ["099720109477"] # Canonical

    filter {
        name   = "name"
        values = ["ubuntu/images/hvm-ssd*/ubuntu-jammy-22.04-amd64-server-*"]
    }

    filter {
        name   = "virtualization-type"
        values = ["hvm"]
    }
}

resource "aws_instance" "wireguard_instance" {
    ami           = data.aws_ami.ubuntu.id
    instance_type = "t2.micro"
    subnet_id     = var.subnet_id

    iam_instance_profile = var.instance_profile_name

    vpc_security_group_ids = [var.security_group_id]

    associate_public_ip_address = true

    user_data = templatefile("${path.module}/user_data.sh", {
        bucket_name = var.bucket_name
    })

    tags = {
        Name = "CloudVPN-WireGuard"
    }
}


# Output instance public IP (to be used for client config)
  output "ec2_public_ip" {
    value = aws_instance.wireguard_instance.public_ip
  }


