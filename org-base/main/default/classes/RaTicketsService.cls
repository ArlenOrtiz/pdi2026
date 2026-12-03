public with sharing class RaTicketsService {

    private static final Integer TAMANHO_PADRAO = 25;
    private static final Integer TAMANHO_MAXIMO = 50;
    private static final Integer DESLOCAMENTO_MAXIMO = 2000;
    private static final Integer ERRO_PARAMETRO_INVALIDO = 4000;
    private static final Integer ERRO_PAGINA_ALEM_DO_LIMITE = 4001;

    private static final String PARAM_DATA_MINIMA = 'last_modification_date[gte]';
    private static final String PARAM_ORDEM = 'sort[last_modification_date]';
    private static final String PARAM_TAMANHO = 'page[size]';
    private static final String PARAM_NUMERO = 'page[number]';

    public class ErroRaException extends Exception {
        public Integer status;
        public Integer codigo;

        public ErroRaException(Integer status, Integer codigo, String mensagem) {
            this(mensagem);
            this.status = status;
            this.codigo = codigo;
        }
    }

    public static Map<String, Object> buscar(Map<String, String> parametros) {
        Datetime desde = lerData(parametros.get(PARAM_DATA_MINIMA));
        String direcao = lerOrdem(parametros.get(PARAM_ORDEM));
        Integer tamanho = Math.min(lerInteiro(parametros.get(PARAM_TAMANHO), PARAM_TAMANHO, TAMANHO_PADRAO), TAMANHO_MAXIMO);
        Integer numero = lerInteiro(parametros.get(PARAM_NUMERO), PARAM_NUMERO, 1);
        Integer deslocamento = (numero - 1) * tamanho;

        if (deslocamento > DESLOCAMENTO_MAXIMO) {
            throw new ErroRaException(400, ERRO_PAGINA_ALEM_DO_LIMITE, 'Página fora do limite do simulador.');
        }

        Map<String, Object> binds = new Map<String, Object>();
        String filtro = '';
        if (desde != null) {
            filtro = ' WHERE CA_DataUltimaModificacao__c >= :desde';
            binds.put('desde', desde);
        }

        Integer total = Database.countQueryWithBinds(
            'SELECT COUNT() FROM CA_TicketRA__c' + filtro, binds, AccessLevel.USER_MODE
        );

        binds.put('tamanho', tamanho);
        binds.put('deslocamento', deslocamento);
        String consulta = 'SELECT Id, Name, CreatedDate, CA_DataUltimaModificacao__c, CA_Ativo__c, CA_Status__c, '
            + 'CA_Titulo__c, CA_Descricao__c, CA_NomeConsumidor__c, CA_EmailConsumidor__c, '
            + 'CA_Nota__c, CA_Resolvido__c, CA_PodeSolicitarAvaliacao__c, '
            + '(SELECT Id, CA_Tipo__c, CA_Mensagem__c, CreatedDate FROM Interacoes__r ORDER BY CreatedDate ASC, Id ASC) '
            + 'FROM CA_TicketRA__c' + filtro
            + ' ORDER BY CA_DataUltimaModificacao__c ' + direcao + ', Id ' + direcao
            + ' LIMIT :tamanho OFFSET :deslocamento';
        List<CA_TicketRA__c> tickets = Database.queryWithBinds(consulta, binds, AccessLevel.USER_MODE);

        List<Object> dados = new List<Object>();
        for (CA_TicketRA__c ticket : tickets) {
            dados.add(montarTicket(ticket));
        }

        return new Map<String, Object>{
            'data' => dados,
            'meta' => new Map<String, Object>{
                'page' => new Map<String, Object>{ 'number' => numero, 'size' => tamanho },
                'total' => total
            }
        };
    }

    private static Map<String, Object> montarTicket(CA_TicketRA__c ticket) {
        List<Object> interacoes = new List<Object>();
        for (CA_InteracaoRA__c interacao : (ticket.Interacoes__r ?? new List<CA_InteracaoRA__c>())) {
            interacoes.add(new Map<String, Object>{
                'ticket_interaction_id' => interacao.Id,
                'ticket_interaction_type_id' => Integer.valueOf(interacao.CA_Tipo__c),
                'message' => interacao.CA_Mensagem__c,
                'creation_date' => formatarData(interacao.CreatedDate)
            });
        }

        return new Map<String, Object>{
            'id' => ticket.Id,
            'source_external_id' => ticket.Name,
            'creation_date' => formatarData(ticket.CreatedDate),
            'last_modification_date' => formatarData(ticket.CA_DataUltimaModificacao__c),
            'active' => ticket.CA_Ativo__c,
            'ra_status' => new List<Integer>{ Integer.valueOf(ticket.CA_Status__c) },
            'customer' => new Map<String, Object>{
                'name' => ticket.CA_NomeConsumidor__c,
                'email' => ticket.CA_EmailConsumidor__c
            },
            'complaint_title' => ticket.CA_Titulo__c,
            'complaint_content' => ticket.CA_Descricao__c,
            'interactions' => interacoes,
            'rating' => ticket.CA_Nota__c == null ? '-1' : String.valueOf(ticket.CA_Nota__c.intValue()),
            'resolved_issue' => ticket.CA_Resolvido__c,
            'request_evaluation' => ticket.CA_PodeSolicitarAvaliacao__c
        };
    }

    private static String formatarData(Datetime data) {
        return data == null ? null : data.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'');
    }

    private static Datetime lerData(String texto) {
        if (String.isBlank(texto)) {
            return null;
        }
        String valor = texto.trim();
        if (valor.length() == 19) {
            valor += 'Z';
        }
        try {
            return (Datetime) JSON.deserialize('"' + valor + '"', Datetime.class);
        } catch (Exception e) {
            throw new ErroRaException(400, ERRO_PARAMETRO_INVALIDO, 'Data inválida em ' + PARAM_DATA_MINIMA + ': ' + texto);
        }
    }

    private static String lerOrdem(String texto) {
        if (String.isBlank(texto)) {
            return 'ASC';
        }
        String valor = texto.trim().toUpperCase();
        if (valor != 'ASC' && valor != 'DESC') {
            throw new ErroRaException(400, ERRO_PARAMETRO_INVALIDO, 'Valor inválido em ' + PARAM_ORDEM + ': use ASC ou DESC.');
        }
        return valor;
    }

    private static Integer lerInteiro(String texto, String nomeParametro, Integer padrao) {
        if (String.isBlank(texto)) {
            return padrao;
        }
        Integer valor;
        try {
            valor = Integer.valueOf(texto.trim());
        } catch (TypeException e) {
            throw new ErroRaException(400, ERRO_PARAMETRO_INVALIDO, 'Valor inválido em ' + nomeParametro + ': ' + texto);
        }
        if (valor < 1) {
            throw new ErroRaException(400, ERRO_PARAMETRO_INVALIDO, nomeParametro + ' deve ser maior que zero.');
        }
        return valor;
    }
}