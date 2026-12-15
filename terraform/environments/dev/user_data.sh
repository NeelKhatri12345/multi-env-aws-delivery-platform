#!/bin/bash
set -euxo pipefail

# Amazon Linux 2023: install Docker and ensure SSM Agent is running (no application image pull).
dnf install -y docker
systemctl enable docker
systemctl start docker

systemctl enable amazon-ssm-agent
systemctl restart amazon-ssm-agent