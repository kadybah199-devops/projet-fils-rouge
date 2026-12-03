pipeline {
  agent any

  environment {
    DOCKERHUB_USER = 'kady199'
    DOCKER_IMAGE_REPO = "${DOCKERHUB_USER}/ic-webapp"
  }

  parameters {
    booleanParam(name: 'BUMP_VERSION', defaultValue: false, description: 'If true, bump patch version, commit releases.txt and push tag')
  }

  stages {
    stage('Checkout') {
      steps { checkout scm }
    }

    stage('Read metadata') {
      steps {
        script {
          def lines = readFile('releases.txt').readLines()
          env.ODOO_URL = lines[0].split()[1]
          env.PGADMIN_URL = lines[1].split()[1]
          env.VERSION = lines[2].split()[1]
          echo "Read VERSION=${env.VERSION} ODOO_URL=${env.ODOO_URL} PGADMIN_URL=${env.PGADMIN_URL}"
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
              script {
                  def image = "${env.DOCKER_IMAGE_REPO}:${env.VERSION}"

                  sh '''
                      echo "$DH_PSW" | docker login \
                          -u "$DH_USER" \
                          --password-stdin
                  '''

                  sh "docker build -t ${image} ."
                  sh "docker push ${image}"

                  env.IMAGE = image
              }
          }
      }
   }
  stage('Smoke Test') {
      steps {
          sh '''
              docker stop smoke-test || true
              docker rm smoke-test || true
              docker run -d --name smoke-test --network jenkins-net "${IMAGE}"

              SMOKE_IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' smoke-test)
              echo "Waiting for application at http://${SMOKE_IP}:8080..."

              i=0
              until curl -fs "http://${SMOKE_IP}:8080" >/dev/null 2>&1; do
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
      post {
          always {
              sh 'docker stop smoke-test || true && docker rm smoke-test || true'
          }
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
            -u $SSH_USER \
            --private-key $ANSIBLE_SSH_KEY \
            -e web_image=kady199/ic-webapp:1.0 \
            ansible/deploy.yml \
            --ssh-common-args='-o StrictHostKeyChecking=no'
        '''
      }
    }
 }
   
  stage('Tag & Release') {
    when {
      // On déclenche uniquement sur la branche main (ou master)
      branch 'main'
    }
    steps {
      script {
        def cur = sh(script: '''awk 'NR==3{print $2}' releases.txt''', returnStdout: true).trim()
        echo "Current version: ${cur}"

        def parts = cur.tokenize('.')
        def major = (parts.size() > 0 ? parts[0] : '0').toInteger()
        def minor = (parts.size() > 1 ? parts[1] : '0').toInteger()
        def patch = (parts.size() > 2 ? parts[2] : '0').toInteger()

        def newver = "${major}.${minor}.${patch + 1}"
        echo "New version: ${newver}"

        sh "sed -i 's/^VERSION .*/VERSION ${newver}/' releases.txt"
        sh "git config user.email \"jenkins@local\""
        sh "git config user.name \"jenkins\""
        sh "git add releases.txt"
        sh "git commit -m \"Bump version to ${newver}\" || echo 'no changes to commit'"
        sh "git tag -a v${newver} -m \"Release ${newver}\" || true"

        withCredentials([string(credentialsId: 'github-token', variable: 'GITHUB_TOKEN')]) {
          sh "git remote set-url origin https://${GITHUB_TOKEN}@github.com/eazytraining/projet-fils-rouge.git || true"
          sh "git push https://${GITHUB_TOKEN}@github.com/eazytraining/projet-fils-rouge.git HEAD || echo 'push failed'"
          sh "git push https://${GITHUB_TOKEN}@github.com/eazytraining/projet-fils-rouge.git --tags || echo 'push tags failed'"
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
