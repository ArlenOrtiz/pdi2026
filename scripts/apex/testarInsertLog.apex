Savepoint sp = Database.setSavepoint();
LogsDTO l = CodeLogger.createLogDTO('Org Base', 'GET', 'Teste de insert do log', 'callout:CA_OrgBase',
    null, 'resposta de teste', 'CA_Empreendimento__c', 200, UserInfo.getUserId(), null);
insert new CA_Log__c(
    CA_Type__c = l.type,
    CA_Method__c = l.method,
    CA_Detail__c = l.detail,
    CA_Endpoint__c = l.endpoint,
    CA_Response__c = l.response,
    CA_Source__c = l.source,
    CA_StatusCode__c = l.statusCode,
    CA_User__c = l.userId
);
System.debug('INSERT DO LOG OK');
Database.rollback(sp);