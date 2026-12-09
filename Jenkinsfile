pipeline {
  agent any

  environment {
    DOCKERHUB_USER = 'kady199'
    DOCKER_IMAGE_REPO = "${DOCKERHUB_USER}/ic-webapp"
    GITHUB_REPO_URL = 'https://github.com/kadybah199-devops/projet-fils-rouge.git'
  }

  parameters {
    booleanParam(
      name: 'BUMP_VERSION',
      defaultValue: false,
      description: 'Mettre à jour la version, créer le commit et pousser le tag sur main'
    )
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

          echo "VERSION=${env.VERSION}"
          echo "ODOO_URL=${env.ODOO_URL}"
          echo "PGADMIN_URL=${env.PGADMIN_URL}"
          echo "IMAGE=${env.IMAGE}"
        }
      }
    }

    stage('Build Docker image') {
      steps {
        sh 'docker build -t "$IMAGE" .'
      }
    }

    stage('Smoke Test') {
      steps {
        sh '''
          docker stop test-ic-webapp || true
          docker rm test-ic-webapp || true

          docker run -d \
            --name test-ic-webapp \
            --network jenkins-tools_default \
            "$IMAGE"

          SMOKE_IP="$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' test-ic-webapp)"

          i=0
          until curl -fs "http://${SMOKE_IP}:8080/" >/dev/null 2>&1
          do
            i=$((i + 1))

            if [ "$i" -ge 20 ]; then
              echo "Application failed to start"
              docker logs test-ic-webapp
              exit 1
            fi

            echo "Waiting for application at http://${SMOKE_IP}:8080/ ($i/20)"
            sleep 3
          done

          echo "Smoke test passed!"
        '''
      }
      post {
        always {
          sh 'docker stop test-ic-webapp || true; docker rm test-ic-webapp || true'
        }
      }
    }

    stage('Push Docker image') {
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
            docker push "$IMAGE"
          '''
        }
      }
    }

    stage('Deploy with Ansible') {
      steps {
        withCredentials([
          sshUserPrivateKey(
            credentialsId: 'ansible-ssh-key',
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
              -e "webapp_odoo_url=${ODOO_URL}" \
              -e "webapp_pgadmin_url=${PGADMIN_URL}" \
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
          def currentVersion = sh(
            script: "awk 'NR==3{print \$2}' releases.txt",
            returnStdout: true
          ).trim()

          def parts = currentVersion.tokenize('.')
          def major = parts[0].toInteger()
          def minor = parts[1].toInteger()
          def patch = parts.size() > 2 ? parts[2].toInteger() : 0

          def newVersion = "${major}.${minor}.${patch + 1}"
          def tag = "v${newVersion}"

          echo "Current version: ${currentVersion}"
          echo "New version: ${newVersion}"

          withCredentials([
            string(credentialsId: 'github-token',
                  variable: 'GH_TOKEN')
          ]) {
            sh """
              set -e

              sed -i 's/^VERSION .*/VERSION ${newVersion}/' releases.txt

              git config user.email 'jenkins@local'
              git config user.name 'jenkins'

              git add releases.txt
              git commit -m 'Bump version to ${newVersion}'

              git tag -a '${tag}' -m 'Release ${tag}'

              git remote set-url origin \
                'https://github.com/kadybah199-devops/projet-fils-rouge.git'

              git push origin HEAD:main
              git push origin '${tag}'

              export GH_TOKEN
              gh release create '${tag}' \
                --repo 'kadybah199-devops/projet-fils-rouge' \
                --title 'Release ${tag}' \
                --notes 'Version ${newVersion} de ic-webapp.'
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
      echo "Pipeline réussi. Image: ${env.IMAGE ?: 'non définie'}"
    }
    failure {
      echo 'Pipeline failed.'
    }
  }
}
