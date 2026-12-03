@isTest
private class DeleteLogsBatchTest {
    @TestSetup
    static void createData(){
        String type = 'Integration';
        String endpoint = 'http://locahost:3000';
        String method = 'POST';
        String detail = 'REST Integration using POST';
        String payload = '{"test":true,"create":false}';
        String response = '{"data":{"success":true,"message":"Success"}}';
        String source = 'recordId';
        Integer statusCode = 200;
        Id userId = UserInfo.getUserId();

        LogsDTO logData = new LogsDTO();
        logData.type = type;
        logData.endpoint = endpoint;
        logData.method = method;
        logData.detail = detail;
        logData.payload = payload;
        logData.response = response;
        logData.source = source;
        logData.statusCode = statusCode;
        logData.userId = userId;
        CodeLogger.createLog(logData);
        CodeLogger.createLog(logData);
        CodeLogger.createLog(logData);
        CodeLogger.createLog(logData);

    }

    @isTest
    static void testBatchRetainsNewLogs() {
        // Set retention to 30 days
        CA_CodeLogger__c codeLogger = new CA_CodeLogger__c();
        codeLogger.CA_LogRetentionDays__c = 30;
        insert codeLogger;

        System.assertEquals(4, [SELECT COUNT() FROM CA_Log__c], 'Should have 4 logs initially');
        
        Test.startTest();
        DeleteLogsBatch batchDeleteLogs = new DeleteLogsBatch();
        Database.executeBatch(batchDeleteLogs);
        Test.stopTest();
        
        System.assertEquals(5, [SELECT COUNT() FROM CA_Log__c], 'Recent logs should be retained');
    }
}