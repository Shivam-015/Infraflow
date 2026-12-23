pipeline {
    agent any

    environment {
        DOCKERHUB_CREDENTIALS = 'dockerhubcred'
        GITHUB_CREDENTIALS    = 'github-token'
        // Docker Hub namespace. Defaults to the owner's account; to test with another
        // account set a global env var DOCKERHUB_NS in Manage Jenkins > System.
        DOCKER_NS             = "${env.DOCKERHUB_NS ?: 'shivamgupta51'}"
        DOCKER_IMAGE_DJANGO   = "${DOCKER_NS}/infraflow-app"
        DOCKER_IMAGE_NGINX    = "${DOCKER_NS}/infraflow-nginx"
        REPO_URL              = 'https://github.com/Shivam-015/Infraflow.git'
    }

    options {
        timeout(time: 1, unit: 'HOURS')
        disableConcurrentBuilds()
    }

    // A local Jenkins cannot receive GitHub webhooks without a public tunnel, so
    // it polls Git every ~2 minutes. This is what makes the pipeline automatic.
    triggers {
        pollSCM('H/2 * * * *')
    }

    stages {
        stage('Checkout Source') {
            steps {
                git branch: 'main', url: "${REPO_URL}"
                script {
                    env.IMAGE_TAG = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
                    env.SKIP_CI = sh(
                        script: 'git log -1 --pretty=%B | grep -q "\\[skip ci\\]" && echo true || echo false',
                        returnStdout: true
                    ).trim()
                    if (env.SKIP_CI == 'true') {
                        echo 'Release commit detected; skipping build stages to prevent a CI loop.'
                    }
                }
            }
        }

        stage('Run Unit Tests') {
            when { expression { env.SKIP_CI != 'true' } }
            steps {
                sh '''
                    cp .env.example .env
                    docker compose up -d --wait db
                    docker compose run --rm web_app python manage.py test
                '''
            }
            post {
                always {
                    sh 'docker compose down --volumes --remove-orphans || true'
                }
            }
        }

        stage('Build Docker Images') {
            when { expression { env.SKIP_CI != 'true' } }
            steps {
                sh """
                    docker build -t ${DOCKER_IMAGE_DJANGO}:${IMAGE_TAG} -t ${DOCKER_IMAGE_DJANGO}:latest -f app/Dockerfile app/
                    docker build -t ${DOCKER_IMAGE_NGINX}:${IMAGE_TAG} -t ${DOCKER_IMAGE_NGINX}:latest -f nginx/Dockerfile nginx/
                    docker run --rm ${DOCKER_IMAGE_DJANGO}:${IMAGE_TAG} python -c 'import django; print(django.get_version())'
                """
            }
        }

        stage('Push Images to Registry') {
            when { expression { env.SKIP_CI != 'true' } }
            steps {
                withCredentials([usernamePassword(credentialsId: "${DOCKERHUB_CREDENTIALS}", usernameVariable: 'DOCKER_USER', passwordVariable: 'DOCKER_PASS')]) {
                    sh """
                        echo "\$DOCKER_PASS" | docker login -u "\$DOCKER_USER" --password-stdin
                        docker push ${DOCKER_IMAGE_DJANGO}:${IMAGE_TAG}
                        docker push ${DOCKER_IMAGE_DJANGO}:latest
                        docker push ${DOCKER_IMAGE_NGINX}:${IMAGE_TAG}
                        docker push ${DOCKER_IMAGE_NGINX}:latest
                    """
                }
            }
        }

        stage('Update GitOps Chart Config') {
            when { expression { env.SKIP_CI != 'true' } }
            steps {
                // Argo CD notices this commit and rolls out the new image tag.
                sh """
                    sed -i 's/^  tag: .*/  tag: "${IMAGE_TAG}"/' helm/infraflow-stack/values.yaml
                    sed -i 's#^  djangoRepository: .*#  djangoRepository: ${DOCKER_IMAGE_DJANGO}#' helm/infraflow-stack/values.yaml
                    sed -i 's#^  nginxRepository: .*#  nginxRepository: ${DOCKER_IMAGE_NGINX}#' helm/infraflow-stack/values.yaml
                    git config user.email "jenkins@infraflow.local"
                    git config user.name "Jenkins CI"
                    git add helm/infraflow-stack/values.yaml
                    git diff --cached --quiet || git commit -m "ci(release): deploy ${IMAGE_TAG} [skip ci]"
                """
            }
        }

        stage('Push GitOps Release Commit') {
            when { expression { env.SKIP_CI != 'true' } }
            steps {
                withCredentials([string(credentialsId: "${GITHUB_CREDENTIALS}", variable: 'GITHUB_TOKEN')]) {
                    sh '''
                        if git log -1 --pretty=%B | grep -q "ci(release):"; then
                          git remote set-url origin "https://x-access-token:${GITHUB_TOKEN}@github.com/Shivam-015/Infraflow.git"
                          git push origin HEAD:main
                        else
                          echo "No GitOps change to push."
                        fi
                    '''
                }
            }
        }
    }

    post {
        success { echo 'Pipeline OK. Argo CD will deploy the new tag.' }
        failure { echo 'Pipeline failed. Check the stage logs.' }
    }
}
