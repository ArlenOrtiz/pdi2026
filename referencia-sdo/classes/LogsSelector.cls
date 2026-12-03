public with sharing class LogsSelector {
    public String baseQuery;
    public String fromQuery = ' FROM CA_Log__c ';
    public String whereQuery;
    public String query;

    public LogsSelector() {
        this.baseQuery = 'SELECT Id, CreatedDate, CA_Type__c, CA_Method__c, CA_StatusCode__c, CA_Source__c, CA_Payload__c, CA_Response__c, CA_Endpoint__c, CA_Detail__c, CA_User__c, CA_ErrorDescription__c';
        this.whereQuery = '';
        makeQueryString();
    }

    private void makeQueryString(){
        this.query = this.baseQuery + this.fromQuery + this.whereQuery;
    }

    public List<String> getLogTypes() {
        List<String> types = new List<String>();
        
        for(AggregateResult ar : [
            SELECT CA_Type__c type
            FROM CA_Log__c
            WHERE CA_Type__c != null
            GROUP BY CA_Type__c
            ORDER BY CA_Type__c
        ]) {
            types.add((String)ar.get('type'));
        }
        
        return types;
    }
    
    public List<CA_Log__c> getLogs(String typeFilter, String methodFilter, String statusFilter) {
        this.whereQuery = ' WHERE Id != null';
        
        if (String.isNotBlank(typeFilter)) {
            this.whereQuery += ' AND CA_Type__c = :typeFilter';
        }
        
        if (String.isNotBlank(methodFilter)) {
            this.whereQuery += ' AND CA_Method__c = :methodFilter';
        }
        
        if (String.isNotBlank(statusFilter)) {
            if (statusFilter == 'success') {
                this.whereQuery += ' AND CA_StatusCode__c >= 200 AND CA_StatusCode__c < 300';
            } else if (statusFilter == 'error') {
                this.whereQuery += ' AND (CA_StatusCode__c < 200 OR CA_StatusCode__c >= 300)';
            }
        }
        
        this.whereQuery += ' ORDER BY CreatedDate DESC';
        makeQueryString();
        
        return Database.query(this.query);
    }
    
    public List<CA_Log__c> getPaginatedLogs(String typeFilter, String methodFilter, String statusFilter, Integer limitSize, Integer offsetSize) {
        this.whereQuery = ' WHERE Id != null';
        
        if (String.isNotBlank(typeFilter)) {
            this.whereQuery += ' AND CA_Type__c = :typeFilter';
        }
        
        if (String.isNotBlank(methodFilter)) {
            this.whereQuery += ' AND CA_Method__c = :methodFilter';
        }
        
        if (String.isNotBlank(statusFilter)) {
            if (statusFilter == 'success') {
                this.whereQuery += ' AND CA_StatusCode__c >= 200 AND CA_StatusCode__c < 300';
            } else if (statusFilter == 'error') {
                this.whereQuery += ' AND (CA_StatusCode__c < 200 OR CA_StatusCode__c >= 300)';
            }
        }
        
        this.whereQuery += ' ORDER BY CreatedDate DESC LIMIT :limitSize OFFSET :offsetSize';
        makeQueryString();
        
        return Database.query(this.query);
    }
    
    public Integer getLogsCount(String typeFilter, String methodFilter, String statusFilter) {
        String countQuery = 'SELECT COUNT() FROM CA_Log__c WHERE Id != null';
        
        if (String.isNotBlank(typeFilter)) {
            countQuery += ' AND CA_Type__c = :typeFilter';
        }
        
        if (String.isNotBlank(methodFilter)) {
            countQuery += ' AND CA_Method__c = :methodFilter';
        }
        
        if (String.isNotBlank(statusFilter)) {
            if (statusFilter == 'success') {
                countQuery += ' AND CA_StatusCode__c >= 200 AND CA_StatusCode__c < 300';
            } else if (statusFilter == 'error') {
                countQuery += ' AND (CA_StatusCode__c < 200 OR CA_StatusCode__c >= 300)';
            }
        }
        
        return Database.countQuery(countQuery);
    }
}