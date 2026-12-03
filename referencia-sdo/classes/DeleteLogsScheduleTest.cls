@isTest
private class DeleteLogsScheduleTest {
    @isTest
    static void testScheduleExecution() {
        try{
            System.schedule('DeleteLogsScheduleTest', '0 0 2 * * ?', new DeleteLogsSchedule());
            System.assert(true, 'Should have run successfully');
        }catch(Exception e){
            System.assert(false, 'Should have run successfully');
        }
    }
}