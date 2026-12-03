@isTest
private class LogsServiceTest {
    
    @TestSetup
    static void setupTestData() {
        CA_Log__c log1 = new CA_Log__c(
            CA_Type__c = 'API',
            CA_Method__c = 'GET',
            CA_StatusCode__c = 200,
            CA_Source__c = 'Test',
            CA_Payload__c = '{"test":"data"}',
            CA_Response__c = '{"success":true}',
            CA_Endpoint__c = 'https://api.test.com/endpoint',
            CA_Detail__c = 'Test detail'
        );
        
        CA_Log__c log2 = new CA_Log__c(
            CA_Type__c = 'Integration',
            CA_Method__c = 'POST',
            CA_StatusCode__c = 400,
            CA_Source__c = 'Test',
            CA_Payload__c = '{"test":"data"}',
            CA_Response__c = '{"error":"Bad Request"}',
            CA_Endpoint__c = 'https://integration.test.com/endpoint',
            CA_Detail__c = 'Error detail'
        );
        
        CA_Log__c log3 = new CA_Log__c(
            CA_Type__c = 'API',
            CA_Method__c = 'POST',
            CA_StatusCode__c = 500,
            CA_Source__c = 'Test',
            CA_Payload__c = '{"test":"data"}',
            CA_Response__c = '{"error":"Internal Server Error"}',
            CA_Endpoint__c = 'https://api.test.com/error',
            CA_Detail__c = 'Error detail',
            CA_ErrorDescription__c = 'Internal Server Error'
        );
        
        CA_Log__c log4 = new CA_Log__c(
            CA_Type__c = 'Integration',
            CA_Method__c = 'GET',
            CA_StatusCode__c = 201,
            CA_Source__c = 'Test',
            CA_Payload__c = '{"test":"data"}',
            CA_Response__c = '{"success":true}',
            CA_Endpoint__c = 'https://integration.test.com/success',
            CA_Detail__c = 'Success detail'
        );
        
        insert new List<CA_Log__c>{log1, log2, log3, log4};
    }
    
    @isTest
    static void testGetLogTypes() {
        LogsService service = new LogsService();
        
        Test.startTest();
        List<String> types = service.getLogTypes();
        Test.stopTest();
        
        System.assertEquals(2, types.size(), 'Should return 2 types');
        System.assert(types.contains('API'), 'Should include API type');
        System.assert(types.contains('Integration'), 'Should include Integration type');
    }
    
    @isTest
    static void testGetLogs_NoFilters() {
        LogsService service = new LogsService();
        
        Test.startTest();
        List<LogsDTO> logs = service.getLogs(null, null, null);
        Test.stopTest();
        
        System.assertEquals(4, logs.size(), 'Should return all logs');
    }
    
    @isTest
    static void testGetLogs_WithTypeFilter() {
        LogsService service = new LogsService();
        
        Test.startTest();
        List<LogsDTO> logs = service.getLogs('API', null, null);
        Test.stopTest();
        
        System.assertEquals(2, logs.size(), 'Should return only API logs');
        for(LogsDTO dto : logs) {
            System.assertEquals('API', dto.type, 'All logs should be API type');
        }
    }
    
    @isTest
    static void testGetLogs_WithMethodFilter() {
        LogsService service = new LogsService();
        
        Test.startTest();
        List<LogsDTO> logs = service.getLogs(null, 'GET', null);
        Test.stopTest();
        
        System.assertEquals(2, logs.size(), 'Should return only GET logs');
        for(LogsDTO dto : logs) {
            System.assertEquals('GET', dto.method, 'All logs should be GET method');
        }
    }
    
    @isTest
    static void testGetLogs_WithSuccessStatusFilter() {
        LogsService service = new LogsService();
        
        Test.startTest();
        List<LogsDTO> logs = service.getLogs(null, null, 'success');
        Test.stopTest();
        
        System.assertEquals(2, logs.size(), 'Should return only success logs');
        for(LogsDTO dto : logs) {
            System.assert(dto.statusCode >= 200 && dto.statusCode < 300, 'All logs should have success status');
        }
    }
    
    @isTest
    static void testGetLogs_WithErrorStatusFilter() {
        LogsService service = new LogsService();
        
        Test.startTest();
        List<LogsDTO> logs = service.getLogs(null, null, 'error');
        Test.stopTest();
        
        System.assertEquals(2, logs.size(), 'Should return only error logs');
        for(LogsDTO dto : logs) {
            System.assert(dto.statusCode < 200 || dto.statusCode >= 300, 'All logs should have error status');
        }
    }
    
    @isTest
    static void testGetLogs_WithMultipleFilters() {
        LogsService service = new LogsService();
        
        Test.startTest();
        List<LogsDTO> logs = service.getLogs('API', 'GET', 'success');
        Test.stopTest();
        
        System.assertEquals(1, logs.size(), 'Should return only matching logs');
        System.assertEquals('API', logs[0].type, 'Log should be API type');
        System.assertEquals('GET', logs[0].method, 'Log should be GET method');
        System.assertEquals(200, logs[0].statusCode, 'Log should have success status');
    }
    
    @isTest
    static void testGetPaginatedLogs_DefaultValues() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Object> result = service.getPaginatedLogs(null, null, null, null, null);
        Test.stopTest();
        
        List<LogsDTO> records = (List<LogsDTO>)result.get('records');
        Integer totalRecords = (Integer)result.get('totalRecords');
        
        System.assertEquals(4, totalRecords, 'Should return total of 4 records');
        System.assertEquals(4, records.size(), 'Should return all available records (4), not exceeding default page size of 15');
        System.assert(records.size() <= 15, 'Should not exceed default page size of 15');
    }
    
    @isTest
    static void testGetPaginatedLogs_WithPageSize() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Object> result = service.getPaginatedLogs(null, null, null, 2, null);
        Test.stopTest();
        
        List<LogsDTO> records = (List<LogsDTO>)result.get('records');
        Integer totalRecords = (Integer)result.get('totalRecords');
        
        System.assertEquals(4, totalRecords, 'Should return total of 4 records');
        System.assertEquals(2, records.size(), 'Should return 2 records per page');
    }
    
    @isTest
    static void testGetPaginatedLogs_WithPageNumber() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Object> result = service.getPaginatedLogs(null, null, null, 2, 2);
        Test.stopTest();
        
        List<LogsDTO> records = (List<LogsDTO>)result.get('records');
        Integer totalRecords = (Integer)result.get('totalRecords');
        
        System.assertEquals(4, totalRecords, 'Should return total of 4 records');
        System.assertEquals(2, records.size(), 'Should return 2 records for page 2');
    }
    
    @isTest
    static void testGetPaginatedLogs_WithFilters() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Object> result = service.getPaginatedLogs('API', 'GET', 'success', 10, 1);
        Test.stopTest();
        
        List<LogsDTO> records = (List<LogsDTO>)result.get('records');
        Integer totalRecords = (Integer)result.get('totalRecords');
        
        System.assertEquals(1, totalRecords, 'Should return total of 1 matching record');
        System.assertEquals(1, records.size(), 'Should return 1 record');
        System.assertEquals('API', records[0].type, 'Log should be API type');
    }
    
    @isTest
    static void testGetLogsStatistics_NoFilters() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Decimal> statistics = service.getLogsStatistics(null, null, null);
        Test.stopTest();
        
        System.assert(statistics.containsKey('successPercentage'), 'Should contain successPercentage');
        System.assert(statistics.containsKey('errorPercentage'), 'Should contain errorPercentage');
        System.assertEquals(50, statistics.get('successPercentage'), 'Should have 50% success');
        System.assertEquals(50, statistics.get('errorPercentage'), 'Should have 50% error');
    }
    
    @isTest
    static void testGetLogsStatistics_WithTypeFilter() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Decimal> statistics = service.getLogsStatistics('API', null, null);
        Test.stopTest();
        
        System.assert(statistics.containsKey('successPercentage'), 'Should contain successPercentage');
        System.assert(statistics.containsKey('errorPercentage'), 'Should contain errorPercentage');
    }
    
    @isTest
    static void testGetLogsStatistics_WithSuccessFilter() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Decimal> statistics = service.getLogsStatistics(null, null, 'success');
        Test.stopTest();
        
        System.assertEquals(100, statistics.get('successPercentage'), 'Should have 100% success when filtered');
        System.assertEquals(0, statistics.get('errorPercentage'), 'Should have 0% error when filtered');
    }
    
    @isTest
    static void testGetLogsStatistics_WithErrorFilter() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Decimal> statistics = service.getLogsStatistics(null, null, 'error');
        Test.stopTest();
        
        System.assertEquals(0, statistics.get('successPercentage'), 'Should have 0% success when filtered');
        System.assertEquals(100, statistics.get('errorPercentage'), 'Should have 100% error when filtered');
    }
    
    @isTest
    static void testGetLogsStatistics_WithMethodFilter() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Decimal> statistics = service.getLogsStatistics(null, 'GET', null);
        Test.stopTest();
        
        System.assert(statistics.containsKey('successPercentage'), 'Should contain successPercentage');
        System.assert(statistics.containsKey('errorPercentage'), 'Should contain errorPercentage');
    }
    
    @isTest
    static void testGetLogsStatistics_EmptyResult() {
        LogsService service = new LogsService();
        
        Test.startTest();
        Map<String, Decimal> statistics = service.getLogsStatistics('NonExistent', null, null);
        Test.stopTest();
        
        System.assertEquals(0, statistics.get('successPercentage'), 'Should have 0% success when no records');
        System.assertEquals(0, statistics.get('errorPercentage'), 'Should have 0% error when no records');
    }
    
    @isTest
    static void testGetLogs_DTOMapping() {
        LogsService service = new LogsService();
        
        Test.startTest();
        List<LogsDTO> logs = service.getLogs('API', 'GET', null);
        Test.stopTest();
        
        System.assertEquals(1, logs.size(), 'Should return 1 log');
        LogsDTO dto = logs[0];
        System.assertNotEquals(null, dto.id, 'DTO should have id');
        System.assertEquals('API', dto.type, 'DTO should have correct type');
        System.assertEquals('GET', dto.method, 'DTO should have correct method');
        System.assertEquals(200, dto.statusCode, 'DTO should have correct status code');
        System.assertNotEquals(null, dto.createdDate, 'DTO should have created date');
    }
}