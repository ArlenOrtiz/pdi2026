/**
 * Regra de negócio da integração: buscar empreendimentos e unidades da org de origem
 * e gravar na Explorer de forma atômica (IT-561 §4.3.3, {Funcionalidade}Service).
 */
public with sharing class OrgOriginEmpreendimentosService {

    // ===== Tipos de falha =====
    public static final String TIPO_AUTENTICACAO = 'AUTENTICACAO';
    public static final String TIPO_INDISPONIVEL = 'INDISPONIVEL';
    public static final String TIPO_REJEITADA = 'REJEITADA';
    public static final String TIPO_RESPOSTA_INVALIDA = 'RESPOSTA_INVALIDA';
    public static final String TIPO_GRAVACAO = 'GRAVACAO';
    public static final String TIPO_NAO_TRATADA = 'NAO_TRATADA';

    private static final Integer HTTP_NAO_AUTORIZADO = 401;
    private static final Integer HTTP_ERRO_SERVIDOR = 500;
    // Falha sem resposta HTTP (exceção de callout, resposta inválida, gravação, não tratada).
    // O Log Viewer do pacote classifica sucesso/erro pelo CA_StatusCode__c (2xx = sucesso):
    // com status nulo o log não apareceria em nenhum dos dois filtros
    public static final Integer STATUS_FALHA_INTERNA = 0;

    // ===== Valores dos logs que o próprio Service monta (mesmo padrão da ApiBase) =====
    private static final String OBJETO_ORIGEM = 'CA_Empreendimento__c';
    private static final String DETALHE_LOG = 'Integração de ' + OBJETO_ORIGEM + ' com ' + OrgOriginApiBase.SYSTEM_NAME;
    private static final String METODO_GET = 'GET';
    private static final String METODO_UPSERT = 'UPSERT';
    private static final String METODO_APEX = 'APEX';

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
    public static void importar() {
        OrgOriginGetEmpreendimentosApi api = new OrgOriginGetEmpreendimentosApi();
        FalhaIntegracaoException falha;
        try {
            // 1. TODOS os callouts primeiro; 2. só então grava (com rollback se falhar)
            gravar(consultarEmpreendimentos(api));
        } catch (FalhaIntegracaoException e) {
            falha = e;
        }
        // 3. Logs por último, depois do rollback: um por chamada (IT-561) + o motivo da falha
        registrarLogs(api.getLogs(), falha);
    }

    // Chamado pelo Finalizer quando o Queue termina com exceção não tratada (ex.: LimitException)
    public static void registrarFalhaNaoTratada(String tipoExcecao, String mensagem) {
        registrarLogs(new List<LogsDTO>(), new FalhaIntegracaoException(
            TIPO_NAO_TRATADA, tipoExcecao + ': ' + mensagem, null, METODO_APEX));
    }

    // ===== Busca completa: todas as páginas de empreendimentos e de unidades =====
    @TestVisible
    private static List<EmpreendimentosDTO.EmpreendimentoDTO> consultarEmpreendimentos(OrgOriginGetEmpreendimentosApi api) {
        List<EmpreendimentosDTO.EmpreendimentoDTO> todos = new List<EmpreendimentosDTO.EmpreendimentoDTO>();

        EmpreendimentosDTO.PaginaDTO pagina = lerPagina(enviar(api));
        todos.addAll(pagina.empreendimentos);

        while (!pagina.done) {
            api.irParaProximaPagina(pagina.nextRecordsUrl);
            pagina = lerPagina(enviar(api));
            todos.addAll(pagina.empreendimentos);
        }

        for (EmpreendimentosDTO.EmpreendimentoDTO emp : todos) {
            completarUnidades(api, emp);
        }
        return todos;
    }

    private static void completarUnidades(OrgOriginGetEmpreendimentosApi api, EmpreendimentosDTO.EmpreendimentoDTO emp) {
        validarPaginacao(emp.unidadesDone, emp.unidadesNextRecordsUrl);

        while (!emp.unidadesDone) {
            api.irParaProximaPagina(emp.unidadesNextRecordsUrl);
            EmpreendimentosDTO.PaginaUnidadesDTO pagina = lerPaginaUnidades(enviar(api));
            emp.unidades.addAll(pagina.unidades);
            emp.unidadesDone = pagina.done;
            emp.unidadesNextRecordsUrl = pagina.nextRecordsUrl;
        }
    }

    // ===== Envio e classificação da falha =====
    private static String enviar(OrgOriginGetEmpreendimentosApi api) {
        try {
            api.send(OrgOriginGetEmpreendimentosApi.SEM_CORPO);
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
        if (status >= HTTP_ERRO_SERVIDOR) {
            return TIPO_INDISPONIVEL;
        }
        return TIPO_REJEITADA;
    }

    private static String descrever(String tipo, String causa) {
        if (tipo == TIPO_AUTENTICACAO) {
            return 'Falha de autenticação na ' + OrgOriginApiBase.SYSTEM_NAME + ': ' + causa;
        }
        if (tipo == TIPO_INDISPONIVEL) {
            return OrgOriginApiBase.SYSTEM_NAME + ' indisponível: ' + causa;
        }
        return 'Requisição rejeitada pela ' + OrgOriginApiBase.SYSTEM_NAME + ': ' + causa;
    }

    // ===== Parse protegido: conteúdo fora do contrato vira RESPOSTA_INVALIDA =====
    private static EmpreendimentosDTO.PaginaDTO lerPagina(String body) {
        EmpreendimentosDTO.PaginaDTO pagina;
        try {
            pagina = EmpreendimentosDTO.parse(body);
        } catch (Exception e) {
            throw respostaInvalida();
        }
        validarPaginacao(pagina.done, pagina.nextRecordsUrl);
        return pagina;
    }

    private static EmpreendimentosDTO.PaginaUnidadesDTO lerPaginaUnidades(String body) {
        EmpreendimentosDTO.PaginaUnidadesDTO pagina;
        try {
            pagina = EmpreendimentosDTO.parseUnidades(body);
        } catch (Exception e) {
            throw respostaInvalida();
        }
        validarPaginacao(pagina.done, pagina.nextRecordsUrl);
        return pagina;
    }

    // Garante que o loop nunca rode com done nulo ou sem URL da próxima página
    private static void validarPaginacao(Boolean done, String proximaUrl) {
        if (done == null || (!done && String.isBlank(proximaUrl))) {
            throw respostaInvalida();
        }
    }

    // A chamada respondeu 200, então o log dela (com a resposta) já existe na ApiBase
    private static FalhaIntegracaoException respostaInvalida() {
        return new FalhaIntegracaoException(TIPO_RESPOSTA_INVALIDA,
            'Resposta inválida da ' + OrgOriginApiBase.SYSTEM_NAME, null, METODO_GET);
    }

    // ===== Gravação atômica =====
    private static void gravar(List<EmpreendimentosDTO.EmpreendimentoDTO> dtos) {
        // Converter DTO -> sObjects (só memória)
        List<CA_Empreendimento__c> empreendimentos = new List<CA_Empreendimento__c>();
        List<CA_Unidade__c> unidades = new List<CA_Unidade__c>();
        Datetime agora = Datetime.now();

        for (EmpreendimentosDTO.EmpreendimentoDTO dto : dtos) {
            empreendimentos.add(montarEmpreendimento(dto, agora));
            for (EmpreendimentosDTO.UnidadeDTO unidade : dto.unidades) {
                unidades.add(montarUnidade(unidade, dto.codigo));
            }
        }

        // Savepoint ANTES do primeiro DML
        Savepoint sp = Database.setSavepoint();

        // Upsert por ID externo com allOrNone = false: devolve o resultado de cada registro,
        // para logar TODOS os erros com o código. Unidades só se todos os empreendimentos passaram.
        List<String> erros = coletarErros(
            Database.upsert(empreendimentos, CA_Empreendimento__c.CA_CodigoEmpreendimento__c, false),
            empreendimentos, CA_Empreendimento__c.CA_CodigoEmpreendimento__c);
        if (erros.isEmpty()) {
            erros.addAll(coletarErros(
                Database.upsert(unidades, CA_Unidade__c.CA_CodigoUnidade__c, false),
                unidades, CA_Unidade__c.CA_CodigoUnidade__c));
        }

        // Qualquer erro: desfaz TUDO (atomicidade) antes de qualquer log
        if (!erros.isEmpty()) {
            Database.rollback(sp);
            throw new FalhaIntegracaoException(TIPO_GRAVACAO,
                'Falha ao gravar ' + erros.size() + ' registro(s): ' + String.join(erros, ' | '),
                null, METODO_UPSERT);
        }
    }

    // Monta "CODIGO: mensagem [campos]" para cada registro que falhou
    private static List<String> coletarErros(
            List<Database.UpsertResult> resultados, List<SObject> registros, Schema.SObjectField campoCodigo) {
        List<String> erros = new List<String>();
        for (Integer i = 0; i < resultados.size(); i++) {
            if (resultados[i].isSuccess()) {
                continue;
            }
            for (Database.Error erro : resultados[i].getErrors()) {
                erros.add(registros[i].get(campoCodigo) + ': ' + erro.getMessage() + ' ' + erro.getFields());
            }
        }
        return erros;
    }

    // ===== Conversões DTO -> sObject =====
    private static CA_Empreendimento__c montarEmpreendimento(
            EmpreendimentosDTO.EmpreendimentoDTO dto, Datetime agora) {
        return new CA_Empreendimento__c(
            Name = dto.nome,
            CA_CodigoEmpreendimento__c = dto.codigo,
            CA_Cidade__c = dto.cidade,
            CA_UF__c = dto.uf,
            CA_Status__c = dto.status,
            CA_PrevisaoEntrega__c = dto.previsaoEntrega,
            CA_DataUltimaIntegracao__c = agora
        );
    }

    private static CA_Unidade__c montarUnidade(
            EmpreendimentosDTO.UnidadeDTO dto, String codigoEmpreendimento) {
        return new CA_Unidade__c(
            Name = dto.nome,
            CA_CodigoUnidade__c = dto.codigo,
            // Liga ao pai pelo código externo, sem SOQL
            CA_Empreendimento__r = new CA_Empreendimento__c(
                CA_CodigoEmpreendimento__c = codigoEmpreendimento),
            CA_Andar__c = dto.andar,
            CA_Status__c = dto.status,
            CA_AreaPrivativa__c = dto.areaPrivativa,
            CA_Dormitorios__c = dto.dormitorios,
            CA_Vagas__c = dto.vagas,
            CA_ValorTabela__c = dto.valorTabela
        );
    }

    // ===== Logs (IT-561: um por chamada, gravados direto pelo CodeLogger) =====
    private static void registrarLogs(List<LogsDTO> logsChamadas, FalhaIntegracaoException falha) {
        List<LogsDTO> logs = new List<LogsDTO>(logsChamadas);
        if (falha != null) {
            String motivo = limitar(falha.tipo + ': ' + falha.getMessage(), CA_Log__c.CA_ErrorDescription__c);
            LogsDTO ultimaChamada = logs.isEmpty() ? null : logs[logs.size() - 1];
            if (ultimaChamada != null && !isSucessoHttp(ultimaChamada.statusCode)) {
                // A própria chamada falhou (401, 4xx, 5xx): o log dela já tem endpoint, status e resposta
                ultimaChamada.errorDescription = motivo;
            } else {
                // A falha não é uma resposta HTTP de erro: log próprio, com status de falha interna,
                // para não marcar como erro uma chamada que deu 200
                logs.add(CodeLogger.createLogDTO(
                    OrgOriginApiBase.SYSTEM_NAME, falha.metodo, DETALHE_LOG, OrgOriginApiBase.NAMED_CREDENTIAL,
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
