#!/bin/bash
set -euxo pipefail

# Amazon Linux 2023: Docker and SSM Agent (same bootstrap as development; no app image pull).
dnf install -y docker
systemctl enable docker
systemctl start docker

systemctl enable amazon-ssm-agent
systemctl restart amazon-ssm-agent