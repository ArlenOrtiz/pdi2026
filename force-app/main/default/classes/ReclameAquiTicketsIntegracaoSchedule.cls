public with sharing class ReclameAquiTicketsIntegracaoSchedule implements Schedulable {

    public static final String NOME_JOB = 'Integracao Reclame Aqui Tickets';
    public static final String CRON_A_CADA_HORA = '0 0 * * * ?';

    public void execute(SchedulableContext context) {
        System.enqueueJob(new ReclameAquiTicketsIntegracaoQueueable());
    }

    public static Id agendar() {
        return System.schedule(NOME_JOB, CRON_A_CADA_HORA, new ReclameAquiTicketsIntegracaoSchedule());
    }
}