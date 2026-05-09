// init.groovy.d/auto-trigger.groovy
// Runs once when Jenkins starts — triggers the pipeline job automatically

import jenkins.model.Jenkins
import hudson.model.FreeStyleProject
import java.util.logging.Logger

def logger = Logger.getLogger('auto-trigger')

Thread.start {
    sleep(30000) // wait 30s for Jenkins to fully start

    def jenkins = Jenkins.instanceOrNull
    if (jenkins == null) return

    def job = jenkins.getItemByFullName('devsecops-pipeline')
    if (job != null) {
        logger.info('Auto-triggering devsecops-pipeline...')
        job.scheduleBuild2(0)
    } else {
        logger.warning('devsecops-pipeline job not found yet — will be created by JCasC seed')
    }
}
