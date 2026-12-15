locals {
  deploy_container_name  = "platform-demo"
  deploy_previous_name   = "platform-demo-previous"
  deploy_health_url      = "http://127.0.0.1:8000/health"
  deploy_health_attempts = 30
  deploy_health_sleep    = 2
  deploy_command_timeout = 600
}

# Production SSM deployment document. Independent of enable_compute: the document
# itself is just an SSM artifact and does not require the target instance to exist.
resource "aws_ssm_document" "deploy_platform_demo_prod" {
  name            = "meadp-deploy-platform-demo-prod"
  document_type   = "Command"
  document_format = "YAML"

  content = <<-DOC
    schemaVersion: '2.2'
    description: Deploy platform-demo Docker container from ECR (production) using an immutable image tag (40-char hex).
    parameters:
      ImageTag:
        type: String
        description: Image tag to deploy (40 lowercase hexadecimal characters).
        allowedPattern: '^[0-9a-f]{40}$'
    mainSteps:
      - action: aws:runShellScript
        name: deployPlatformDemo
        inputs:
          timeoutSeconds: '${local.deploy_command_timeout}'
          runCommand:
            - |
              #!/bin/bash
              set -euo pipefail

              IMAGE_TAG="{{ ImageTag }}"
              IMAGE_URI="${local.ecr_repository_url}:$IMAGE_TAG"
              REGISTRY="${local.ecr_registry_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
              CONTAINER_NAME="${local.deploy_container_name}"
              PREVIOUS_NAME="${local.deploy_previous_name}"
              HEALTH_URL="${local.deploy_health_url}"
              HAD_PREVIOUS=0
              REPLACEMENT_STARTED=0

              container_exists() { docker ps -a --format '{{.Names}}' | grep -qx "$1"; }
              container_running() { docker ps --format '{{.Names}}' | grep -qx "$1"; }
              check_health() {
                local attempts=${local.deploy_health_attempts}
                local i
                for i in $(seq 1 "$attempts"); do
                  if curl -sf "$HEALTH_URL" >/dev/null 2>&1; then return 0; fi
                  sleep ${local.deploy_health_sleep}
                done
                return 1
              }

              # Activate a named container and verify it is running and healthy.
              # Returns 0 only when the application responds to /health.
              activate_and_verify() {
                local name="$1"
                docker start "$name" 2>/dev/null || true
                if ! container_running "$name"; then
                  echo "ERROR: Container $name failed to start."
                  return 1
                fi
                if ! check_health; then
                  echo "ERROR: Container $name started but /health did not respond."
                  return 1
                fi
                return 0
              }

              restore_previous_and_exit() {
                set +e
                if [ "$REPLACEMENT_STARTED" -eq 1 ]; then
                  echo "--- Failed container logs ---"
                  docker logs "$CONTAINER_NAME" 2>&1 || true
                  docker rm -f "$CONTAINER_NAME" 2>/dev/null || true
                  if [ "$HAD_PREVIOUS" -eq 1 ] && container_exists "$PREVIOUS_NAME"; then
                    echo "Restoring previous container."
                    docker rename "$PREVIOUS_NAME" "$CONTAINER_NAME"
                    if activate_and_verify "$CONTAINER_NAME"; then
                      echo "Previous container restored and healthy."
                    else
                      echo "ERROR: Previous container could not be restored to a healthy state."
                    fi
                  fi
                fi
                exit 1
              }

              # --- Reconcile stale state from an interrupted deployment ---
              if container_exists "$CONTAINER_NAME" && container_exists "$PREVIOUS_NAME"; then
                if container_running "$CONTAINER_NAME" && check_health; then
                  echo "Current container healthy; removing stale previous."
                  docker rm -f "$PREVIOUS_NAME" 2>/dev/null || true
                else
                  echo "Current container unhealthy; attempting to restore previous."
                  docker stop "$CONTAINER_NAME" 2>/dev/null || true
                  docker rename "$PREVIOUS_NAME" "${local.deploy_previous_name}-recovery"
                  docker rename "$CONTAINER_NAME" "$PREVIOUS_NAME"
                  docker rename "${local.deploy_previous_name}-recovery" "$CONTAINER_NAME"
                  if activate_and_verify "$CONTAINER_NAME"; then
                    echo "Previous container restored and healthy; removing unhealthy candidate."
                    docker rm -f "$PREVIOUS_NAME" 2>/dev/null || true
                  else
                    echo "ERROR: Previous container also unhealthy; preserving both for investigation."
                    docker stop "$CONTAINER_NAME" 2>/dev/null || true
                    docker rename "$CONTAINER_NAME" "$PREVIOUS_NAME"
                    docker rename "$PREVIOUS_NAME" "$CONTAINER_NAME" 2>/dev/null || true
                    echo "Containers preserved. Manual intervention required."
                    exit 1
                  fi
                fi
              elif ! container_exists "$CONTAINER_NAME" && container_exists "$PREVIOUS_NAME"; then
                echo "Current absent; restoring previous."
                docker rename "$PREVIOUS_NAME" "$CONTAINER_NAME"
                if activate_and_verify "$CONTAINER_NAME"; then
                  echo "Previous container restored and healthy."
                else
                  echo "ERROR: Restored previous container is not healthy. Deployment aborted."
                  echo "Container platform-demo preserved for investigation."
                  exit 1
                fi
              fi

              # --- Phase 1: ECR auth and pull before any container replacement ---
              aws ecr get-login-password --region ${var.aws_region} | docker login --username AWS --password-stdin "$REGISTRY"
              docker pull "$IMAGE_URI"

              # --- Phase 2: Replace only after the image is available locally ---
              if container_exists "$CONTAINER_NAME"; then
                HAD_PREVIOUS=1
                docker rename "$CONTAINER_NAME" "$PREVIOUS_NAME"
                docker stop "$PREVIOUS_NAME" || true
              fi
              REPLACEMENT_STARTED=1

              if ! docker run -d --name "$CONTAINER_NAME" --restart unless-stopped \
                -p 127.0.0.1:8000:8000 \
                -e APP_VERSION="$IMAGE_TAG" \
                "$IMAGE_URI"; then
                restore_previous_and_exit
              fi

              if check_health; then
                echo "Health check passed."
                if [ "$HAD_PREVIOUS" -eq 1 ] && container_exists "$PREVIOUS_NAME"; then
                  docker rm -f "$PREVIOUS_NAME" 2>/dev/null || true
                fi
                exit 0
              fi

              restore_previous_and_exit
  DOC

  tags = {
    Component   = "deployment"
    Purpose     = "ssm-deploy-platform-demo-prod"
    Environment = "production"
    Name        = "meadp-deploy-platform-demo-prod"
  }
}