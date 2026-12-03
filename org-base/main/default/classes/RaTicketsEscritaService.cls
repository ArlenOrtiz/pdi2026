public with sharing class RaTicketsEscritaService {

    private static final String TIPO_RESPOSTA_PUBLICA = '2';
    private static final String TIPO_MENSAGEM_PRIVADA = '3';
    private static final String STATUS_NAO_RESPONDIDO = '5';
    private static final Integer JANELA_REPETICAO_MINUTOS = 15;

    private static final Integer ERRO_PARAMETRO_INVALIDO = 4000;
    private static final Integer ERRO_NAO_ENCONTRADO = 4040;
    private static final Integer ERRO_INATIVO = 4090;
    private static final Integer ERRO_NAO_RESPONDIDO = 4093;
    private static final Integer ERRO_MENSAGEM_REPETIDA = 40930;

    public static void responderPublicamente(String idTicket, String mensagem) {
        exigirMensagem(mensagem);
        CA_TicketRA__c ticket = buscarTicketAtivo(idTicket);
        impedirRepeticao(ticket.Id, TIPO_RESPOSTA_PUBLICA, mensagem);
        registrarInteracao(ticket.Id, TIPO_RESPOSTA_PUBLICA, mensagem);
    }

    public static void enviarMensagemPrivada(String idTicket, String mensagem) {
        exigirMensagem(mensagem);
        CA_TicketRA__c ticket = buscarTicketAtivo(idTicket);
        if (ticket.CA_Status__c == STATUS_NAO_RESPONDIDO) {
            throw new RaTicketsService.ErroRaException(409, ERRO_NAO_RESPONDIDO,
                'Ticket ainda não respondido publicamente.');
        }
        impedirRepeticao(ticket.Id, TIPO_MENSAGEM_PRIVADA, mensagem);
        registrarInteracao(ticket.Id, TIPO_MENSAGEM_PRIVADA, mensagem);
    }

    public static void solicitarAvaliacao(String idTicket) {
        CA_TicketRA__c ticket = buscarTicketAtivo(idTicket);
        if (!ticket.CA_PodeSolicitarAvaliacao__c) {
            throw new RaTicketsService.ErroRaException(409, ERRO_NAO_RESPONDIDO,
                'Ticket sem resposta pública ou com avaliação já solicitada.');
        }
        ticket.CA_PodeSolicitarAvaliacao__c = false;
        update as user ticket;   // o before update do ticket atualiza a data de modificação
    }

    private static void exigirMensagem(String mensagem) {
        if (String.isBlank(mensagem)) {
            throw new RaTicketsService.ErroRaException(400, ERRO_PARAMETRO_INVALIDO,
                'O campo message é obrigatório.');
        }
    }

    private static CA_TicketRA__c buscarTicketAtivo(String idTexto) {
        if (String.isBlank(idTexto)) {
            throw new RaTicketsService.ErroRaException(400, ERRO_PARAMETRO_INVALIDO,
                'O campo id é obrigatório.');
        }
        Id idTicket;
        try {
            idTicket = Id.valueOf(idTexto.trim());
        } catch (StringException e) {
            throw naoEncontrado();   // um id malformado é, para quem chama, um ticket que não existe
        }

        List<CA_TicketRA__c> tickets = [
            SELECT Id, CA_Ativo__c, CA_Status__c, CA_PodeSolicitarAvaliacao__c
            FROM CA_TicketRA__c
            WHERE Id = :idTicket
            WITH USER_MODE
            LIMIT 1
        ];
        if (tickets.isEmpty()) {
            throw naoEncontrado();
        }
        if (!tickets[0].CA_Ativo__c) {
            throw new RaTicketsService.ErroRaException(409, ERRO_INATIVO, 'Ticket inativo.');
        }
        return tickets[0];
    }

    private static RaTicketsService.ErroRaException naoEncontrado() {
        return new RaTicketsService.ErroRaException(404, ERRO_NAO_ENCONTRADO, 'Ticket não encontrado.');
    }

    // CA_Mensagem__c é Long Text Area: não dá para filtrar por ela no SOQL, então comparamos no Apex.
    // equals, não ==: em Apex o == entre Strings ignora maiúsculas/minúsculas.
    private static void impedirRepeticao(Id idTicket, String tipo, String mensagem) {
        Datetime limite = Datetime.now().addMinutes(-JANELA_REPETICAO_MINUTOS);
        for (CA_InteracaoRA__c recente : [
                SELECT CA_Mensagem__c
                FROM CA_InteracaoRA__c
                WHERE CA_Ticket__c = :idTicket AND CA_Tipo__c = :tipo AND CreatedDate >= :limite
                WITH USER_MODE]) {
            if (mensagem.equals(recente.CA_Mensagem__c)) {
                throw new RaTicketsService.ErroRaException(409, ERRO_MENSAGEM_REPETIDA,
                    'Mensagem repetida: aguarde ' + JANELA_REPETICAO_MINUTOS + ' minutos para enviar o mesmo texto.');
            }
        }
    }

    private static void registrarInteracao(Id idTicket, String tipo, String mensagem) {
        insert as user new CA_InteracaoRA__c(
            CA_Ticket__c = idTicket,
            CA_Tipo__c = tipo,
            CA_Mensagem__c = mensagem
        );
    }
}