#!groovy

// sbt resolves and publishes Pennsieve libraries through AWS CodeArtifact with a
// short-lived token from the agent's instance role (see build.sbt); no Jenkins
// credential is involved.
timestamps {
    node('executor') {
        checkout scm

        def commitHash  = sh(returnStdout: true, script: 'git rev-parse HEAD | cut -c-7').trim()
        def imageTag = "${env.BUILD_NUMBER}-${commitHash}"
        def remoteCache = "remote-cache-${imageTag}"
        // Coursier cache per workspace (expanded by the shell in each step): builds
        // sharing an agent otherwise share ~/.cache/coursier, and concurrent sbt
        // processes deadlock on its file locks ("Resource deadlock avoided").
        def sbt = "COURSIER_CACHE=\$WORKSPACE@coursier sbt -Dsbt.log.noformat=true -Dversion=$imageTag -Dremote-cache=$remoteCache"

        try {

            stage('Pre-pull DB Image') {
                // Pre-pull the seeded pennsievedb image (produced by the
                // pennsieve-db-migrations repo) so Testcontainers doesn't race
                // the pull during test startup.
                timeout(10) {
                    sh 'docker pull pennsieve/pennsievedb:latest-seed'
                }
            }

            stage('Build') {
                sh "${sbt} clean compile pushRemoteCache"
                stash name: "${remoteCache}", includes: "${remoteCache}/**/*"
            }

            if (env.BRANCH_NAME != 'main') {
                stage('Test') {
                    unstash name: "${remoteCache}"
                    try {
                        sh "${sbt} clean pullRemoteCache test"
                    } finally {
                        junit '**/target/test-reports/*.xml'
                    }
                }
            } else {
                stage('Publish Jars') {
                    def jars = [
                        'bf-akka-http',
                        'bf-aws',
                        'core',
                        'core-clients',
                        'core-models',
                        'message-templates'
                    ]
                    def publishJarSteps = jars.collectEntries {
                        ["${it}" : generatePublishJarStep(it, sbt, remoteCache)]
                    }
                    publishJarSteps.failFast = true
                    parallel publishJarSteps
                }

                // F3.2 (Sprint 128): 'authorization-service' removed — the Scala
                // authorization-service is being decommissioned (all callers read
                // auth-service; its Dev ECS service is held at 0 tasks, infra#952).
                // Dropping it here stops the service-deploy that was re-applying the
                // Dev leaf and bouncing the scale-to-zero back to 1. Removing it from
                // `services` also drops it from the `containers` publish list below
                // (intended — no new authz images are needed during decommission).
                // Re-add only if the decommission is reverted; the full F3 teardown
                // removes the subproject entirely.
                def services = [
                    'admin',
                    'api',
                    'jobs'
                ]

                def containers = services + [
                    'organization-storage-migration',
                    'unused-organization-migration'
                ]

                stage('Publish Containers') {
                    def publishContainerSteps = containers.collectEntries {
                        ["${it}" : generatePublishContainerStep(it, sbt, imageTag, remoteCache)]
                    }
                    publishContainerSteps.failFast = true
                    parallel publishContainerSteps
                }

                stage('Deploy') {
                    def deploySteps = services.collectEntries {
                        ["${it}" : generateDeployStep(it, imageTag)]
                    }
                    deploySteps.failFast = true
                    parallel deploySteps
                }

                // stage('Python Client Tests') {
                //     build job: 'python-client-ci'
                // }
            }
        } catch (e) {
            currentBuild.result = 'FAILED'
            throw e
        } finally {
            notifyBuild(currentBuild.result)
        }
    }
}

// Generate parallel deploy steps
def generateDeployStep(String service, String imageTag) {
    return {
        build job: "service-deploy/pennsieve-non-prod/us-east-1/dev-vpc-use1/dev/${service}",
        parameters: [
            string(name: 'IMAGE_TAG', value: imageTag),
            string(name: "TERRAFORM_ACTION", value: "apply")
        ]
    }
}

// Generate parallel container publish steps
def generatePublishContainerStep(String service, String sbt, String imageTag, String remoteCache) {
    return {
        node('executor') {
            checkout scm
            unstash name: "${remoteCache}"

            // Handle exceptions to standard service deploys
            def images, tag, buildPath
            switch(service) {
                default:
                    (images, tag) = [[service], imageTag]
                    break
            }

            sh "${sbt} clean pullRemoteCache ${service}/docker"

            for (image in images) {
                if (['clamd', 'discover-pgdump-postgres'].contains(image)) {
                    sh "docker build --no-cache --tag pennsieve/${image}:latest ${buildPath}"
                }
                sh "docker tag pennsieve/${image}:latest pennsieve/${image}:${tag}"
                sh "docker push pennsieve/${image}:latest"
                sh "docker push pennsieve/${image}:${tag}"
            }
        }
    }
}

// Generate parallel jar publish steps
def generatePublishJarStep(String jar, String sbt, String remoteCache) {
    return {
        node('executor') {
            checkout scm
            unstash name: "${remoteCache}"

            retry(3) {
                sh "${sbt} clean pullRemoteCache ${jar}/publish"
            }
        }
    }
}

// Slack build status notifications
def notifyBuild(String buildStatus) {
  // Build status of null means successful
  buildStatus = buildStatus ?: 'SUCCESS'

  def authorName = sh(returnStdout: true, script: 'git --no-pager show --format="%an" --no-patch').trim()
  def color
  def message = "${buildStatus}: Job '${env.JOB_NAME} [${env.BUILD_NUMBER}]' (${env.BUILD_URL}) by ${authorName}"

  if (buildStatus == 'SUCCESS') {
    color = '#00FF00' // Green
  } else {
    color = '#FF0000' // Red
  }

  slackSend(color: color, message: message)
}
