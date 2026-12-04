pipeline {
  agent any

  environment {
    DOCKERHUB_USER = 'kady199'
    DOCKER_IMAGE_REPO = "${DOCKERHUB_USER}/ic-webapp"
    GITHUB_REPO_URL = 'https://github.com/kadybah199-devops/projet-fils-rouge.git'
  }

  parameters {
    booleanParam(name: 'BUMP_VERSION', defaultValue: false, description: 'If true, bump patch version, commit releases.txt and push tag')
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Read metadata') {
      steps {
        script {
          def lines = readFile('releases.txt').readLines()
          env.ODOO_URL = lines[0].split()[1]
          env.PGADMIN_URL = lines[1].split()[1]
          env.VERSION = lines[2].split()[1]
          env.IMAGE = "${env.DOCKER_IMAGE_REPO}:${env.VERSION}"
          echo "Read VERSION=${env.VERSION} ODOO_URL=${env.ODOO_URL} PGADMIN_URL=${env.PGADMIN_URL} IMAGE=${env.IMAGE}"
        }
      }
    }

    stage('Build & Push Docker image') {
      steps {
        withCredentials([
          usernamePassword(
            credentialsId: 'kady199-dockerhub',
            usernameVariable: 'DH_USER',
            passwordVariable: 'DH_PSW'
          )
        ]) {
          sh '''
            echo "$DH_PSW" | docker login -u "$DH_USER" --password-stdin
            docker build -t "$IMAGE" .
            docker push "$IMAGE"
          '''
        }
      }
    }

    stage('Smoke Test') {
      steps {
        sh '''
          docker stop smoke-test || true
          docker rm smoke-test || true

          docker run -d \
            --name smoke-test \
            --network jenkins-net \
            "$IMAGE"

          echo "Waiting for application..."

          i=0
          until curl -fs http://smoke-test:8080 >/dev/null 2>&1
          do
            i=$((i+1))

            if [ "$i" -ge 20 ]; then
              echo "Application failed to start"
              docker logs smoke-test
              exit 1
            fi

            echo "Waiting... ($i/20)"
            sleep 3
          done

          echo "Smoke test passed!"
        '''
      }
    }

    stage('Deploy with Ansible') {
      steps {
        withCredentials([
          sshUserPrivateKey(
            credentialsId: 'jenkins-deploy-key',
            keyFileVariable: 'ANSIBLE_SSH_KEY',
            usernameVariable: 'SSH_USER'
          )
        ]) {
          sh '''
            ansible-playbook \
              -i ansible/inventory.ini \
              -u "$SSH_USER" \
              --private-key "$ANSIBLE_SSH_KEY" \
              -e "web_image=${IMAGE}" \
              ansible/deploy.yml \
              --ssh-common-args='-o StrictHostKeyChecking=no'
          '''
        }
      }
    }

    stage('Tag & Release') {
      when {
        allOf {
          branch 'main'
          expression { params.BUMP_VERSION }
        }
      }
      steps {
        script {
          def cur = sh(script: "awk 'NR==3{print \$2}' releases.txt", returnStdout: true).trim()
          echo "Current version: ${cur}"

          def parts = cur.tokenize('.')
          def major = (parts.size() > 0 ? parts[0] : '0').toInteger()
          def minor = (parts.size() > 1 ? parts[1] : '0').toInteger()
          def patch = (parts.size() > 2 ? parts[2] : '0').toInteger()

          def newver = "${major}.${minor}.${patch + 1}"
          echo "New version: ${newver}"

          withCredentials([string(credentialsId: 'github-token', variable: 'GITHUB_TOKEN')]) {
            sh """
              sed -i 's/^VERSION .*/VERSION ${newver}/' releases.txt
              git config user.email "jenkins@local"
              git config user.name "jenkins"
              git add releases.txt
              git commit -m "Bump version to ${newver}"
              git tag -a "v${newver}" -m "Release ${newver}"
              git remote set-url origin "https://${GITHUB_TOKEN}@github.com/kadybah199-devops/projet-fils-rouge.git"
              git push origin HEAD:main
              git push origin --tags
            """
          }
        }
      }
    }
  }

  post {
    always {
      echo 'Pipeline finished.'
    }
    success {
      echo "Deployed image ${env.IMAGE}"
    }
    failure {
      echo 'Pipeline failed.'
    }
  }
}
