@isTest
private class LogsDTOTest {
    
    @isTest
    static void testDTOMapping() {
        // Criar um registro de log
        CA_Log__c log = new CA_Log__c(
            CA_Type__c = 'API',
            CA_Method__c = 'GET',
            CA_StatusCode__c = 200,
            CA_Source__c = 'Test',
            CA_Payload__c = '{"test":"data"}',
            CA_Response__c = '{"success":true}'
        );
        
        // Testar a criação do DTO a partir do Log
        Test.startTest();
        LogsDTO dto = new LogsDTO(log);
        Test.stopTest();
        
        // Verificar se os campos foram mapeados corretamente
        System.assertEquals(log.Id, dto.id, 'Id should match');
        System.assertEquals(log.CA_Type__c, dto.type, 'Type should match');
        System.assertEquals(log.CA_Method__c, dto.method, 'Method should match');
        System.assertEquals(log.CA_StatusCode__c, dto.statusCode, 'Status code should match');
        System.assertEquals(log.CA_Source__c, dto.source, 'Source should match');
        System.assertEquals(log.CA_Payload__c, dto.payload, 'Payload should match');
        System.assertEquals(log.CA_Response__c, dto.response, 'Response should match');
    }
    
    @isTest
    static void testEmptyConstructor() {
        Test.startTest();
        LogsDTO dto = new LogsDTO();
        Test.stopTest();
        
        System.assertNotEquals(null, dto, 'DTO should be initialized');
    }
}