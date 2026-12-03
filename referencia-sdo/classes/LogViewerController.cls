public with sharing class LogViewerController {

    private static LogsService service = new LogsService();

    @AuraEnabled(cacheable=true)
    public static List<String> getLogTypes() {
        return service.getLogTypes();
    }
    
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getLogs(String typeFilter, String methodFilter, String statusFilter, Integer pageSize, Integer pageNumber) {
        return service.getPaginatedLogs(typeFilter, methodFilter, statusFilter, pageSize, pageNumber);
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Decimal> getLogsStatistics(String typeFilter, String methodFilter, String statusFilter) {
        return service.getLogsStatistics(typeFilter, methodFilter, statusFilter);
    }
}