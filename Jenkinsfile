pipeline {
  agent any

  environment {
    SERVICES = 'api-gateway user-service restaurant-service reservation-service'
    // Pinned version: "latest" was compromised in March 2026
    TRIVY = 'aquasec/trivy:0.69.3'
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
  }
}
