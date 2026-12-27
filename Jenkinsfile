pipeline {
  agent any

  environment {
    SERVICES = 'api-gateway user-service restaurant-service reservation-service'
    // Pinned version: "latest" was compromised in March 2026
    TRIVY = 'aquasec/trivy:0.69.3'
    AWS_DEFAULT_REGION = 'us-east-1'
  }

  stages {
    stage('Build') {
      steps {
        script {
          // Images are tagged with the short commit hash
          env.TAG = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
        }
        sh '''
          for s in $SERVICES; do
            docker build -t $s:$TAG -f $s/Dockerfile .
          done
        '''
      }
    }

    stage('Trivy scan') {
      steps {
        // Scan all four images, then fail if any has a CRITICAL vulnerability
        sh '''
          failed=""
          for s in $SERVICES; do
            docker run --rm \
              -v /var/run/docker.sock:/var/run/docker.sock \
              -v trivy-cache:/root/.cache/ \
              $TRIVY image --scanners vuln --severity CRITICAL --exit-code 1 $s:$TAG \
              || failed="$failed $s"
          done
          if [ -n "$failed" ]; then
            echo "CRITICAL vulnerabilities (or scan error) in:$failed"
            exit 1
          fi
        '''
      }
    }

    stage('Push to ECR') {
      steps {
        // AWS keys come from the Jenkins credentials store, never from Git
        withCredentials([
          string(credentialsId: 'aws-access-key-id', variable: 'AWS_ACCESS_KEY_ID'),
          string(credentialsId: 'aws-secret-access-key', variable: 'AWS_SECRET_ACCESS_KEY'),
          string(credentialsId: 'aws-session-token', variable: 'AWS_SESSION_TOKEN')
        ]) {
          sh '''
            awscli() {
              docker run --rm -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY \
                -e AWS_SESSION_TOKEN -e AWS_DEFAULT_REGION amazon/aws-cli "$@"
            }
            ACCOUNT=$(awscli sts get-caller-identity --query Account --output text)
            REGISTRY=$ACCOUNT.dkr.ecr.$AWS_DEFAULT_REGION.amazonaws.com
            awscli ecr get-login-password | docker login --username AWS --password-stdin $REGISTRY

            for s in $SERVICES; do
              awscli ecr describe-repositories --repository-names restaurant/$s > /dev/null 2>&1 \
                || awscli ecr create-repository --repository-name restaurant/$s > /dev/null
              docker tag $s:$TAG $REGISTRY/restaurant/$s:$TAG
              docker push $REGISTRY/restaurant/$s:$TAG
            done
            docker logout $REGISTRY
          '''
        }
      }
    }
  }
}
