public virtual class HandlerBase {
    @TestVisible
    private static Set<String> bypassedHandlers = new Set<String>();

    private System.TriggerOperation operationType;
    private List<SObject> newList;
    private List<SObject> oldList;
    private Map<Id, SObject> oldMap;

    public void run() {
        if (this.isBypassed()) {
            return;
        }

        switch on this.getOperationType() {
            when BEFORE_INSERT {
                this.beforeInsert(this.getNewList());
            }
            when BEFORE_UPDATE {
                this.beforeUpdate(this.getNewList(), this.getOldMap());
            }
            when BEFORE_DELETE {
                this.beforeDelete(this.getOldList(), this.getOldMap());
            }
            when AFTER_INSERT {
                this.afterInsert(this.getNewList());
            }
            when AFTER_UPDATE {
                this.afterUpdate(this.getNewList(), this.getOldMap());
            }
            when AFTER_DELETE {
                this.afterDelete(this.getOldList(), this.getOldMap());
            }
            when AFTER_UNDELETE {
                this.afterUndelete(this.getNewList());
            }
        }
    }

    protected virtual void beforeInsert(List<SObject> newRecords) {}
    protected virtual void beforeUpdate(List<SObject> newRecords, Map<Id, SObject> oldRecordsMap) {}
    protected virtual void beforeDelete(List<SObject> oldRecords, Map<Id, SObject> oldRecordsMap) {}
    protected virtual void afterInsert(List<SObject> newRecords) {}
    protected virtual void afterUpdate(List<SObject> newRecords, Map<Id, SObject> oldRecordsMap) {}
    protected virtual void afterDelete(List<SObject> oldRecords, Map<Id, SObject> oldRecordsMap) {}
    protected virtual void afterUndelete(List<SObject> newRecords) {}

    public static void bypass(String handlerName) {
        bypassedHandlers.add(handlerName);
    }
    public static void clearBypass(String handlerName) {
        bypassedHandlers.remove(handlerName);
    }
    public static void clearAllBypasses() {
        bypassedHandlers.clear();
    }

    public void setOperationType(System.TriggerOperation operationType) {
        this.operationType = operationType;
    }

    public void setNewList(List<SObject> newList) {
        this.newList = newList;
    }

    public void setOldList(List<SObject> oldList) {
        this.oldList = oldList;
    }

    public void setOldMap(Map<Id, SObject> oldMap) {
        this.oldMap = oldMap;
    }

    private System.TriggerOperation getOperationType() {
        return this.operationType ?? Trigger.operationType;
    }

    private List<SObject> getNewList() {
        return this.newList ?? Trigger.new;
    }

    private List<SObject> getOldList() {
        return this.oldList ?? Trigger.old;
    }
    
    private Map<Id, SObject> getOldMap() {
        return this.oldMap ?? Trigger.oldMap;
    }

    @TestVisible
    private Boolean isBypassed() {
        String handlerName = this.getHandlerName();

        if (bypassedHandlers.contains(handlerName)) {
            return true;
        }

        CA_TriggerControl__c config = CA_TriggerControl__c.getValues(handlerName);
        return config != null && config.CA_Disabled__c;
    }

    @TestVisible
    private String getHandlerName() {
        return String.valueOf(this).split(':')[0];
    }
}