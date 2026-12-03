@isTest
private class LogViewerControllerTest {
    
    @TestSetup
    static void setupTestData() {
        CA_Log__c log1 = new CA_Log__c(
            CA_Type__c = 'Account',
            CA_Method__c = 'GET',
            CA_StatusCode__c = 200,
            CA_Source__c = 'Test',
            CA_Payload__c = '{"test":"data"}',
            CA_Response__c = '{"success":true}'
        );
        
        CA_Log__c log2 = new CA_Log__c(
            CA_Type__c = 'Order',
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
        Test.startTest();
        List<String> types = LogViewerController.getLogTypes();
        Test.stopTest();
        
        System.assertEquals(2, types.size(), 'Should return 2 types');
        System.assert(types.contains('Account'), 'Should include Account type');
        System.assert(types.contains('Order'), 'Should include Order type');
    }
    
    @isTest
    static void testGetLogsNoFilter() {
        Test.startTest();
        Map<String, Object> logs = LogViewerController.getLogs(null, null, null, 10, 1);
        Test.stopTest();
        
    }
    @isTest
    static void testGetLogsWithTypeFilter() {
        Test.startTest();
        Map<String, Object> logs = LogViewerController.getLogs('Account', null, null, 10, 1);
        Test.stopTest();
        
        List<LogsDTO> logList = (List<LogsDTO>)logs.get('records');
        System.assertEquals(1, logList.size(), 'Should return only 1 Account log');
    }
    
    @isTest
    static void testGetLogsWithMethodFilter() {
        Test.startTest();
        Map<String, Object> logs = LogViewerController.getLogs(null, 'POST', null, 10, 1);
        Test.stopTest();
        List<LogsDTO> logList = (List<LogsDTO>)logs.get('records');
        System.assertEquals(1, logList.size(), 'Should return only 1 POST log');
    }
    
    @isTest
    static void testGetLogsWithStatusFilter() {
        Test.startTest();
        Map<String, Object> successLogs = LogViewerController.getLogs(null, null, 'success', 10, 1);
        Map<String, Object> errorLogs = LogViewerController.getLogs(null, null, 'error', 10, 1);
        Test.stopTest();
        List<LogsDTO> successLogList = (List<LogsDTO>)successLogs.get('records');
        List<LogsDTO> errorLogList = (List<LogsDTO>)errorLogs.get('records');
        System.assertEquals(1, successLogList.size(), 'Should return only 1 success log');
        System.assertEquals(1, errorLogList.size(), 'Should return only 1 error log');
    }

    @isTest
    static void testGetLogsStatisticsNoFilter() {
        Test.startTest();
        Map<String, Decimal> stats = LogViewerController.getLogsStatistics(null, null, null);
        Test.stopTest();

        Assert.areEqual(50.0, stats.get('successPercentage'));
        Assert.areEqual(50.0, stats.get('errorPercentage'));
    }

    @isTest
    static void testGetLogsStatisticsWithTypeFilterAccount() {
        Test.startTest();
        Map<String, Decimal> stats = LogViewerController.getLogsStatistics('Account', null, null);
        Test.stopTest();

        Assert.areEqual(100.0, stats.get('successPercentage'));
        Assert.areEqual(0.0, stats.get('errorPercentage'));
    }

    @isTest
    static void testGetLogsStatisticsWithTypeFilterOrder() {
        Test.startTest();
        Map<String, Decimal> stats = LogViewerController.getLogsStatistics('Order', null, null);
        Test.stopTest();

        Assert.areEqual(0.0, stats.get('successPercentage'));
        Assert.areEqual(100.0, stats.get('errorPercentage'));
    }

    @isTest
    static void testGetLogsStatisticsWithStatusFilterSuccess() {
        Test.startTest();
        Map<String, Decimal> stats = LogViewerController.getLogsStatistics(null, null, 'success');
        Test.stopTest();

        Assert.areEqual(100.0, stats.get('successPercentage'));
        Assert.areEqual(0.0, stats.get('errorPercentage'));
    }

    @isTest
    static void testGetLogsStatisticsWithStatusFilterError() {
        Test.startTest();
        Map<String, Decimal> stats = LogViewerController.getLogsStatistics(null, null, 'error');
        Test.stopTest();

        Assert.areEqual(0.0, stats.get('successPercentage'));
        Assert.areEqual(100.0, stats.get('errorPercentage'));
    }

    @isTest
    static void testGetLogsStatisticsWithMethodFilter() {
        Test.startTest();
        Map<String, Decimal> stats = LogViewerController.getLogsStatistics(null, 'GET', null);
        Test.stopTest();

        Assert.areEqual(100.0, stats.get('successPercentage'));
        Assert.areEqual(0.0, stats.get('errorPercentage'));
    }
}