/**
 * Regra de negócio da integração: buscar os tickets do Reclame Aqui (polling por
 * last_modification_date) e gravar como Case, de forma atômica (IT-561 §4.3.3,
 * {Funcionalidade}Service).
 */
public with sharing class ReclameAquiTicketsService {

    // ===== Tipos de falha =====
    public static final String TIPO_AUTENTICACAO = 'AUTENTICACAO';
    public static final String TIPO_LIMITE_REQUISICOES = 'LIMITE_REQUISICOES';
    public static final String TIPO_INDISPONIVEL = 'INDISPONIVEL';
    public static final String TIPO_REJEITADA = 'REJEITADA';
    public static final String TIPO_RESPOSTA_INVALIDA = 'RESPOSTA_INVALIDA';
    public static final String TIPO_GRAVACAO = 'GRAVACAO';
    public static final String TIPO_NAO_TRATADA = 'NAO_TRATADA';

    // A RA API permite 10 requisições por minuto, e a busca do token também conta:
    // 8 páginas + 1 token = 9, com folga
    public static final Integer MAX_PAGINAS_POR_EXECUCAO = 8;

    private static final Integer HTTP_NAO_AUTORIZADO = 401;
    private static final Integer HTTP_MUITAS_REQUISICOES = 429;
    private static final Integer HTTP_ERRO_SERVIDOR = 500;
    // Falha sem resposta HTTP (exceção de callout, resposta inválida, gravação, não tratada).
    // O Log Viewer classifica sucesso/erro pelo CA_StatusCode__c (2xx = sucesso):
    // com status nulo o log não apareceria em nenhum dos dois filtros
    public static final Integer STATUS_FALHA_INTERNA = 0;

    // ===== Valores dos logs que o próprio Service monta (mesmo padrão da ApiBase) =====
    private static final String OBJETO_ORIGEM = 'Case';
    private static final String DETALHE_LOG = 'Integração de ' + OBJETO_ORIGEM + ' com ' + ReclameAquiApiBase.SYSTEM_NAME;
    private static final String METODO_GET = 'GET';
    private static final String METODO_UPSERT = 'UPSERT';
    private static final String METODO_APEX = 'APEX';

    // Valor do picklist padrão Case.Origin (StandardValueSet CaseOrigin) para os Cases vindos da RA
    public static final String ORIGEM_CASO = 'Reclame Aqui';

    // Interrompe a importação e leva o motivo até o importar()
    private class FalhaIntegracaoException extends Exception {
        public String tipo;
        public String resposta;   // causa técnica, quando a falha não é uma resposta HTTP de erro
        public String metodo;

        public FalhaIntegracaoException(String tipo, String mensagem, String resposta, String metodo) {
            this.setMessage(mensagem);
            this.tipo = tipo;
            this.resposta = resposta;
            this.metodo = metodo;
        }
    }

    // ===== Ponto de entrada =====

    /**
     * Importa uma rodada de tickets. Devolve true quando o limite de páginas foi atingido
     * e ainda há tickets a buscar: quem agenda (o Queueable) deve rodar de novo, com atraso.
     */
    public static Boolean importar() {
        ReclameAquiGetTicketsApi api = new ReclameAquiGetTicketsApi(lerMarcaDagua());
        List<ReclameAquiTicketsDTO.TicketDTO> tickets = new List<ReclameAquiTicketsDTO.TicketDTO>();
        Boolean haMaisPaginas = false;
        FalhaIntegracaoException falha;

        try {
            // 1. TODOS os callouts primeiro
            haMaisPaginas = consultar(api, tickets);
        } catch (FalhaIntegracaoException e) {
            falha = e;
        }

        // 2. Só então grava (com rollback se falhar). O que já chegou é gravado mesmo que uma
        // página posterior tenha falhado (ex.: 429): a marca d'água só avança até o último ticket
        // gravado, então nada se perde. Falha de gravação tem prioridade no log.
        if (!tickets.isEmpty()) {
            try {
                gravar(tickets);
            } catch (FalhaIntegracaoException e) {
                falha = e;
            }
        }

        // 3. Logs por último, depois do rollback: um por chamada (IT-561) + o motivo da falha
        registrarLogs(api.getLogs(), falha);
        return falha == null && haMaisPaginas;
    }

    // Chamado pelo Finalizer quando o Queueable termina com exceção não tratada (ex.: LimitException)
    public static void registrarFalhaNaoTratada(String tipoExcecao, String mensagem) {
        registrarLogs(new List<LogsDTO>(), new FalhaIntegracaoException(
            TIPO_NAO_TRATADA, tipoExcecao + ': ' + mensagem, null, METODO_APEX));
    }

    // ===== Marca d'água do polling =====

    // Maior last_modification_date já gravado; nulo na primeira execução (carga inicial)
    private static Datetime lerMarcaDagua() {
        AggregateResult resultado = [SELECT MAX(CA_UltimaModificacaoRA__c) ultima FROM Case];
        return (Datetime) resultado.get('ultima');
    }

    // ===== Busca: até MAX_PAGINAS_POR_EXECUCAO páginas =====

    // Devolve true se parou no limite de páginas e ainda há mais tickets
    private static Boolean consultar(
            ReclameAquiGetTicketsApi api, List<ReclameAquiTicketsDTO.TicketDTO> acumulado) {
        for (Integer numero = 1; numero <= MAX_PAGINAS_POR_EXECUCAO; numero++) {
            api.irParaPagina(numero);
            ReclameAquiTicketsDTO.PaginaDTO pagina = lerPagina(enviar(api));
            acumulado.addAll(pagina.tickets);

            // Última página: acabaram os tickets (a conta usa o total e o tamanho informados pela API)
            if (pagina.tickets.isEmpty() || numero * pagina.tamanho >= pagina.total) {
                return false;
            }
        }
        return true;
    }

    // ===== Envio e classificação da falha =====
    private static String enviar(ReclameAquiGetTicketsApi api) {
        try {
            api.send(ReclameAquiGetTicketsApi.SEM_CORPO);
        } catch (CalloutException e) {
            // A ApiBase não trata CalloutException (rede, timeout, token). Com Named Credential,
            // credencial inválida não gera 401: a plataforma falha ao obter o token e lança a exceção
            String tipo = e.getMessage().containsIgnoreCase('OAuth token') ? TIPO_AUTENTICACAO : TIPO_INDISPONIVEL;
            throw new FalhaIntegracaoException(tipo, descrever(tipo, e.getMessage()), e.getMessage(), METODO_GET);
        }
        if (!api.isSuccess()) {
            String tipo = classificar(api.getStatusCode());
            throw new FalhaIntegracaoException(tipo, descrever(tipo, 'HTTP ' + api.getStatusCode()), null, METODO_GET);
        }
        return api.getResponseBody();
    }

    private static String classificar(Integer status) {
        if (status == HTTP_NAO_AUTORIZADO) {
            return TIPO_AUTENTICACAO;
        }
        if (status == HTTP_MUITAS_REQUISICOES) {
            return TIPO_LIMITE_REQUISICOES;
        }
        if (status >= HTTP_ERRO_SERVIDOR) {
            return TIPO_INDISPONIVEL;
        }
        return TIPO_REJEITADA;
    }

    private static String descrever(String tipo, String causa) {
        if (tipo == TIPO_AUTENTICACAO) {
            return 'Falha de autenticação no ' + ReclameAquiApiBase.SYSTEM_NAME + ': ' + causa;
        }
        if (tipo == TIPO_LIMITE_REQUISICOES) {
            return 'Limite de requisições do ' + ReclameAquiApiBase.SYSTEM_NAME + ' excedido: ' + causa;
        }
        if (tipo == TIPO_INDISPONIVEL) {
            return ReclameAquiApiBase.SYSTEM_NAME + ' indisponível: ' + causa;
        }
        return 'Requisição rejeitada pelo ' + ReclameAquiApiBase.SYSTEM_NAME + ': ' + causa;
    }

    // ===== Parse protegido: conteúdo fora do contrato vira RESPOSTA_INVALIDA =====
    private static ReclameAquiTicketsDTO.PaginaDTO lerPagina(String corpo) {
        ReclameAquiTicketsDTO.PaginaDTO pagina;
        try {
            pagina = ReclameAquiTicketsDTO.parse(corpo);
        } catch (Exception e) {
            throw respostaInvalida();
        }
        validarPagina(pagina);
        return pagina;
    }

    // Garante que a paginação nunca rode sem total/tamanho e que todo ticket tem o que a integração usa
    private static void validarPagina(ReclameAquiTicketsDTO.PaginaDTO pagina) {
        if (pagina.total == null || pagina.tamanho == null || pagina.tamanho < 1) {
            throw respostaInvalida();
        }
        for (ReclameAquiTicketsDTO.TicketDTO ticket : pagina.tickets) {
            if (String.isBlank(ticket.id) || ticket.modificadoEm == null) {
                throw respostaInvalida();
            }
        }
    }

    // A chamada respondeu 200, então o log dela (com a resposta) já existe na ApiBase
    private static FalhaIntegracaoException respostaInvalida() {
        return new FalhaIntegracaoException(TIPO_RESPOSTA_INVALIDA,
            'Resposta inválida do ' + ReclameAquiApiBase.SYSTEM_NAME, null, METODO_GET);
    }

    // ===== Gravação atômica =====
    private static void gravar(List<ReclameAquiTicketsDTO.TicketDTO> dtos) {
        // Um ticket pode aparecer em duas páginas (foi modificado entre as chamadas) e o upsert
        // não aceita o mesmo ID externo duas vezes na lista. Os tickets chegam do mais antigo
        // para o mais novo, então vale a última ocorrência
        Map<String, Case> casosPorTicket = new Map<String, Case>();
        for (ReclameAquiTicketsDTO.TicketDTO dto : dtos) {
            casosPorTicket.put(dto.id, montarCaso(dto));
        }
        List<Case> casos = casosPorTicket.values();

        // Savepoint ANTES do primeiro DML
        Savepoint sp = Database.setSavepoint();

        // Upsert por ID externo com allOrNone = false: devolve o resultado de cada registro,
        // para logar TODOS os erros com o ID do ticket
        List<String> erros = coletarErros(Database.upsert(casos, Case.CA_IdTicketRA__c, false), casos);

        // Qualquer erro: desfaz TUDO (atomicidade) antes de qualquer log
        if (!erros.isEmpty()) {
            Database.rollback(sp);
            throw new FalhaIntegracaoException(TIPO_GRAVACAO,
                'Falha ao gravar ' + erros.size() + ' ticket(s): ' + String.join(erros, ' | '),
                null, METODO_UPSERT);
        }
    }

    // Monta "ID_DO_TICKET: mensagem [campos]" para cada registro que falhou
    private static List<String> coletarErros(List<Database.UpsertResult> resultados, List<Case> casos) {
        List<String> erros = new List<String>();
        for (Integer i = 0; i < resultados.size(); i++) {
            if (resultados[i].isSuccess()) {
                continue;
            }
            for (Database.Error erro : resultados[i].getErrors()) {
                erros.add(casos[i].CA_IdTicketRA__c + ': ' + erro.getMessage() + ' ' + erro.getFields());
            }
        }
        return erros;
    }

    // ===== Conversão DTO -> sObject =====
    private static Case montarCaso(ReclameAquiTicketsDTO.TicketDTO dto) {
        return new Case(
            CA_IdTicketRA__c = dto.id,
            CA_IdPublicoRA__c = dto.idPublico,
            CA_AtivoRA__c = dto.ativo,
            CA_StatusRA__c = statusPrincipal(dto),
            CA_UltimaModificacaoRA__c = dto.modificadoEm,
            CA_NotaRA__c = dto.nota,
            CA_ResolvidoRA__c = dto.resolvido,
            CA_PodeSolicitarAvaliacaoRA__c = dto.podeSolicitarAvaliacao,
            Origin = ORIGEM_CASO,
            Subject = dto.titulo,
            Description = dto.descricao,
            SuppliedName = dto.nomeConsumidor,
            SuppliedEmail = dto.emailConsumidor
        );
    }

    // ra_status é uma lista na RA API; o Case guarda um só. A escolha fica isolada aqui:
    // se a RA passar a mandar vários valores, só este método muda
    private static String statusPrincipal(ReclameAquiTicketsDTO.TicketDTO dto) {
        return dto.statusIds.isEmpty() ? null : String.valueOf(dto.statusIds[0]);
    }

    // ===== Logs (IT-561: um por chamada, gravados direto pelo CodeLogger) =====
    private static void registrarLogs(List<LogsDTO> logsChamadas, FalhaIntegracaoException falha) {
        List<LogsDTO> logs = new List<LogsDTO>(logsChamadas);
        if (falha != null) {
            String motivo = limitar(falha.tipo + ': ' + falha.getMessage(), CA_Log__c.CA_ErrorDescription__c);
            LogsDTO ultimaChamada = logs.isEmpty() ? null : logs[logs.size() - 1];
            if (ultimaChamada != null && !isSucessoHttp(ultimaChamada.statusCode)) {
                // A própria chamada falhou (401, 429, 5xx): o log dela já tem endpoint, status e resposta
                ultimaChamada.errorDescription = motivo;
            } else {
                // A falha não é uma resposta HTTP de erro: log próprio, com status de falha interna,
                // para não marcar como erro uma chamada que deu 200
                logs.add(CodeLogger.createLogDTO(
                    ReclameAquiApiBase.SYSTEM_NAME, falha.metodo, DETALHE_LOG, ReclameAquiApiBase.NAMED_CREDENTIAL,
                    null, falha.resposta, OBJETO_ORIGEM, STATUS_FALHA_INTERNA, UserInfo.getUserId(), motivo));
            }
        }
        CodeLogger.insertLogsDirectly(logs);
    }

    // Mesma regra de sucesso da ApiBase e do Log Viewer: 2xx
    private static Boolean isSucessoHttp(Decimal status) {
        return status != null && status >= 200 && status < 300;
    }

    // Corta no tamanho real do campo (lido da org); acima disso o insert do log falharia em silêncio
    private static String limitar(String texto, Schema.SObjectField campo) {
        return texto == null ? null : texto.abbreviate(campo.getDescribe().getLength());
    }
}