/**
 * Refreshes the Cabopol CRM Analytics datasets on a schedule, so the Cabopol Insights dashboard follows the records.
 * The scheduled run only queues the upload, so it stays short; a class can't be both Schedulable and Queueable.
 *
 * @example
 * CabopolAnalyticsRefreshJob.scheduleHourly();
 */
public with sharing class CabopolAnalyticsRefreshJob implements Schedulable {
    // Not final, so a test can use its own name without meeting the real scheduled job.
    @TestVisible
    private static String jobName = 'Cabopol Insights refresh';
    // Every 3 hours: each run uses one of the 50 External Data jobs allowed per dataset per day on the shared org.
    private static final String EVERY_THREE_HOURS = '0 15 0,3,6,9,12,15,18,21 * * ?';

    /**
     * @param context The scheduled run.
     */
    public void execute(SchedulableContext context) {
        System.enqueueJob(new Upload());
    }

    /**
     * Rebuilds and uploads the datasets.
     */
    public with sharing class Upload implements Queueable {
        /**
         * @param context The queued run.
         */
        public void execute(QueueableContext context) {
            CabopolAnalyticsDatasets.refresh();
        }
    }

    /**
     * Schedules the refresh at a quarter past every third hour, unless it is already scheduled.
     *
     * @return The scheduled job's id, or null if it was already scheduled.
     */
    public static Id scheduleHourly() {
        if (![SELECT Id FROM CronTrigger WHERE CronJobDetail.Name = :jobName WITH SYSTEM_MODE].isEmpty()) {
            return null;
        }
        return System.schedule(jobName, EVERY_THREE_HOURS, new CabopolAnalyticsRefreshJob());
    }
}
