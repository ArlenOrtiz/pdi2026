global class DeleteLogsBatch implements Database.Batchable<sObject> {
    Integer deletedLogCount = 0;
    global Database.QueryLocator start(Database.BatchableContext BC) {

        Decimal logRetention = CA_CodeLogger__c.getInstance().CA_LogRetentionDays__c;
        Integer retentionDays = logRetention != null && logRetention > 0 ? Integer.valueOf(logRetention) : 30;
        Date cutOffDate = Date.today().addDays(-retentionDays);

        return Database.getQueryLocator([SELECT Id FROM CA_Log__c WHERE CreatedDate <= :cutOffDate]);
    }
    
    global void execute(Database.BatchableContext BC, List<CA_Log__c> listLog) {
        delete listLog;
        deletedLogCount += listLog.size();
    }
    
    global void finish(Database.BatchableContext BC) {
        LogsDTO logData = new LogsDTO();
        logData.type = 'Batch';
        logData.method = '';
        logData.detail = 'DELETE';
        logData.endpoint = 'Batch deletion of '+deletedLogCount+' logs.';
        logData.payload = '';
        logData.response = '';
        logData.source = '';
        logData.statusCode = 200;
        logData.userId = UserInfo.getUserId();
        logData.errorDescription = '';
        CodeLogger.createLog(logData);
    }
}