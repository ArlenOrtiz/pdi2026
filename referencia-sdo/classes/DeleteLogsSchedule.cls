global class DeleteLogsSchedule implements Schedulable {
    global void execute(SchedulableContext ctx) {
        DeleteLogsBatch batchDeleteLogs = new DeleteLogsBatch();
        Database.executeBatch(batchDeleteLogs);
    }
}