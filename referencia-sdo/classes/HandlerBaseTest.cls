@isTest
private class HandlerBaseTest {

    private class TestHandler extends HandlerBase {
        public Boolean beforeInsertCalled = false;
        public Boolean beforeUpdateCalled = false;
        public Boolean beforeDeleteCalled = false;
        public Boolean afterInsertCalled = false;
        public Boolean afterUpdateCalled = false;
        public Boolean afterDeleteCalled = false;
        public Boolean afterUndeleteCalled = false;

        protected override void beforeInsert(List<SObject> newRecords) {
            this.beforeInsertCalled = true;
        }

        protected override void beforeUpdate(List<SObject> newRecords, Map<Id, SObject> oldRecordsMap) {
            this.beforeUpdateCalled = true;
        }

        protected override void beforeDelete(List<SObject> oldRecords, Map<Id, SObject> oldRecordsMap) {
            this.beforeDeleteCalled = true;
        }

        protected override void afterInsert(List<SObject> newRecords) {
            this.afterInsertCalled = true;
        }

        protected override void afterUpdate(List<SObject> newRecords, Map<Id, SObject> oldRecordsMap) {
            this.afterUpdateCalled = true;
        }

        protected override void afterDelete(List<SObject> oldRecords, Map<Id, SObject> oldRecordsMap) {
            this.afterDeleteCalled = true;
        }

        protected override void afterUndelete(List<SObject> newRecords) {
            this.afterUndeleteCalled = true;
        }
    }

    @isTest
    static void testRunBeforeInsert() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.BEFORE_INSERT);
        handler.setNewList(new List<SObject>());

        handler.run();

        System.assertEquals(true, handler.beforeInsertCalled);
        System.assertEquals(false, handler.afterInsertCalled);
    }

    @isTest
    static void testRunBeforeUpdate() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.BEFORE_UPDATE);
        handler.setNewList(new List<SObject>());
        handler.setOldMap(new Map<Id, SObject>());

        handler.run();

        System.assertEquals(true, handler.beforeUpdateCalled);
    }

    @isTest
    static void testRunBeforeDelete() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.BEFORE_DELETE);
        handler.setOldList(new List<SObject>());
        handler.setOldMap(new Map<Id, SObject>());

        handler.run();

        System.assertEquals(true, handler.beforeDeleteCalled);
    }

    @isTest
    static void testRunAfterInsert() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.AFTER_INSERT);
        handler.setNewList(new List<SObject>());

        handler.run();

        System.assertEquals(true, handler.afterInsertCalled);
    }

    @isTest
    static void testRunAfterUpdate() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.AFTER_UPDATE);
        handler.setNewList(new List<SObject>());
        handler.setOldMap(new Map<Id, SObject>());

        handler.run();

        System.assertEquals(true, handler.afterUpdateCalled);
    }

    @isTest
    static void testRunAfterDelete() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.AFTER_DELETE);
        handler.setOldList(new List<SObject>());
        handler.setOldMap(new Map<Id, SObject>());

        handler.run();

        System.assertEquals(true, handler.afterDeleteCalled);
    }

    @isTest
    static void testRunAfterUndelete() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.AFTER_UNDELETE);
        handler.setNewList(new List<SObject>());

        handler.run();

        System.assertEquals(true, handler.afterUndeleteCalled);
    }

    @isTest
    static void testRunBypassedViaCodeSkipsExecution() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.AFTER_INSERT);
        handler.setNewList(new List<SObject>());

        String handlerName = handler.getHandlerName();
        HandlerBase.bypass(handlerName);

        handler.run();

        System.assertEquals(false, handler.afterInsertCalled);
    }

    @isTest
    static void testRunBypassedViaCustomSettingSkipsExecution() {
        TestHandler handler = new TestHandler();
        handler.setOperationType(System.TriggerOperation.AFTER_INSERT);
        handler.setNewList(new List<SObject>());

        String handlerName = handler.getHandlerName();
        CA_TriggerControl__c config = new CA_TriggerControl__c();
        config.Name = handlerName;
        config.CA_Disabled__c = true;
        insert config;

        handler.run();

        System.assertEquals(false, handler.afterInsertCalled);
    }

    @isTest
    static void testBypassAddsHandlerToSet() {
        HandlerBase.bypass('TestHandler');

        System.assertEquals(true, HandlerBase.bypassedHandlers.contains('TestHandler'));
    }

    @isTest
    static void testClearBypassRemovesHandler() {
        HandlerBase.bypass('TestHandler');
        HandlerBase.clearBypass('TestHandler');

        System.assertEquals(false, HandlerBase.bypassedHandlers.contains('TestHandler'));
    }

    @isTest
    static void testClearAllBypasses() {
        HandlerBase.bypass('HandlerA');
        HandlerBase.bypass('HandlerB');

        HandlerBase.clearAllBypasses();

        System.assertEquals(0, HandlerBase.bypassedHandlers.size());
    }

    @isTest
    static void testIsBypassedReturnsFalseWhenNotBypassed() {
        TestHandler handler = new TestHandler();

        System.assertEquals(false, handler.isBypassed());
    }

    @isTest
    static void testIsBypassedReturnsTrueWhenInSet() {
        TestHandler handler = new TestHandler();
        String handlerName = handler.getHandlerName();

        HandlerBase.bypass(handlerName);

        System.assertEquals(true, handler.isBypassed());
    }

    @isTest
    static void testIsBypassedReturnsFalseWhenCustomSettingEnabled() {
        TestHandler handler = new TestHandler();
        String handlerName = handler.getHandlerName();

        CA_TriggerControl__c config = new CA_TriggerControl__c();
        config.Name = handlerName;
        config.CA_Disabled__c = false;
        insert config;

        System.assertEquals(false, handler.isBypassed());
    }

    @isTest
    static void testGetHandlerNameReturnsClassName() {
        TestHandler handler = new TestHandler();
        String handlerName = handler.getHandlerName();

        System.assert(handlerName.contains('TestHandler'), 'Deve conter TestHandler: ' + handlerName);
    }

    @isTest
    static void testSettersDoNotThrow() {
        TestHandler handler = new TestHandler();

        handler.setOperationType(System.TriggerOperation.AFTER_INSERT);
        handler.setNewList(new List<SObject>());
        handler.setOldList(new List<SObject>());
        handler.setOldMap(new Map<Id, SObject>());

        System.assertNotEquals(null, handler);
    }
}