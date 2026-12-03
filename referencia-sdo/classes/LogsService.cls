public with sharing class LogsService {
    private static LogsSelector selector = new LogsSelector();
    
    public List<String> getLogTypes() {
        return selector.getLogTypes();
    }
    
    public List<LogsDTO> getLogs(String typeFilter, String methodFilter, String statusFilter) {
        List<CA_Log__c> logs = selector.getLogs(typeFilter, methodFilter, statusFilter);
        List<LogsDTO> dtoList = new List<LogsDTO>();
        
        for(CA_Log__c log : logs) {
            dtoList.add(new LogsDTO(log));
        }
        
        return dtoList;
    }
    
    public Map<String, Object> getPaginatedLogs(String typeFilter, String methodFilter, String statusFilter, Integer pageSize, Integer pageNumber) {
        if (pageSize == null) pageSize = 15;
        if (pageNumber == null) pageNumber = 1;
        
        Integer offset = (pageNumber - 1) * pageSize;
        
        List<CA_Log__c> logs = selector.getPaginatedLogs(typeFilter, methodFilter, statusFilter, pageSize, offset);
        Integer totalRecords = selector.getLogsCount(typeFilter, methodFilter, statusFilter);
        
        List<LogsDTO> dtoList = new List<LogsDTO>();
        for(CA_Log__c log : logs) {
            dtoList.add(new LogsDTO(log));
        }
        
        Map<String, Object> result = new Map<String, Object>();
        result.put('records', dtoList);
        result.put('totalRecords', totalRecords);
        
        return result;
    }
    
    public Map<String, Decimal> getLogsStatistics(String typeFilter, String methodFilter, String statusFilter) {
        Map<String, Decimal> statistics = new Map<String, Decimal>();
        
        // Totais por status
        Integer successRecords = selector.getLogsCount(typeFilter, methodFilter, 'success');
        Integer errorRecords = selector.getLogsCount(typeFilter, methodFilter, 'error');
        Integer totalRecords = selector.getLogsCount(typeFilter, methodFilter, null);
        
        // Calcular porcentagens
        Decimal successPercentage = totalRecords > 0 ? (successRecords * 100.0) / totalRecords : 0;
        Decimal errorPercentage = totalRecords > 0 ? (errorRecords * 100.0) / totalRecords : 0;
        if(statusFilter == 'success'){
            successPercentage = 100;
            errorPercentage = 0;
        } else if(statusFilter == 'error'){
            successPercentage = 0;
            errorPercentage = 100;
        }
        // Armazenar estatísticas
        statistics.put('successPercentage', successPercentage);
        statistics.put('errorPercentage', errorPercentage);
        
        return statistics;
    }
}