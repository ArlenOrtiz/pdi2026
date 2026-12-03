@isTest
private class LogsSelectorTest {
    
    @TestSetup
    static void setupTestData() {
        CA_Log__c log1 = new CA_Log__c(
            CA_Type__c = 'API',
            CA_Method__c = 'GET',
            CA_StatusCode__c = 200,
            CA_Source__c = 'Test',
            CA_Payload__c = '{"test":"data"}',
            CA_Response__c = '{"success":true}'
        );
        
        CA_Log__c log2 = new CA_Log__c(
            CA_Type__c = 'Integration',
            CA_Method__c = 'POST',
            CA_StatusCode__c = 400,
            CA_Source__c = 'Test',
            CA_Payload__c = '{"test":"data"}',
            CA_Response__c = '{"error":"Bad Request"}'
        );
        
        insert new List<CA_Log__c>{log1, log2};
    }
    
    @isTest
    static void testGetLogTypes() {
        LogsSelector selector = new LogsSelector();
        
        Test.startTest();
        List<String> types = selector.getLogTypes();
        Test.stopTest();
        
        System.assertEquals(2, types.size(), 'Should return 2 types');
        System.assert(types.contains('API'), 'Should include API type');
        System.assert(types.contains('Integration'), 'Should include Integration type');
    }
    
    @isTest
    static void testGetLogsNoFilter() {
        LogsSelector selector = new LogsSelector();
        
        Test.startTest();
        List<CA_Log__c> logs = selector.getLogs(null, null, null);
        Test.stopTest();
        
        System.assertEquals(2, logs.size(), 'Should return all logs');
    }
    
    @isTest
    static void testGetLogsWithTypeFilter() {
        LogsSelector selector = new LogsSelector();
        
        Test.startTest();
        List<CA_Log__c> logs = selector.getLogs('API', null, null);
        Test.stopTest();
        
        System.assertEquals(1, logs.size(), 'Should return only API logs');
        System.assertEquals('API', logs[0].CA_Type__c, 'Type should be API');
    }
    
    @isTest
    static void testGetLogsWithMethodFilter() {
        LogsSelector selector = new LogsSelector();
        
        Test.startTest();
        List<CA_Log__c> logs = selector.getLogs(null, 'POST', null);
        Test.stopTest();
        
        System.assertEquals(1, logs.size(), 'Should return only POST logs');
        System.assertEquals('POST', logs[0].CA_Method__c, 'Method should be POST');
    }
    
    @isTest
    static void testGetLogsWithStatusFilter() {
        LogsSelector selector = new LogsSelector();
        
        Test.startTest();
        List<CA_Log__c> successLogs = selector.getLogs(null, null, 'success');
        List<CA_Log__c> errorLogs = selector.getLogs(null, null, 'error');
        Test.stopTest();
        
        System.assertEquals(1, successLogs.size(), 'Should return only success logs');
        System.assertEquals(200, successLogs[0].CA_StatusCode__c, 'Status code should be 200');
        
        System.assertEquals(1, errorLogs.size(), 'Should return only error logs');
        System.assertEquals(400, errorLogs[0].CA_StatusCode__c, 'Status code should be 400');
    }
}