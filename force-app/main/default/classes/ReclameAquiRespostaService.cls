/**
 * Envia ao Reclame Aqui a ação que o atendente escolheu no Case: resposta pública,
 * mensagem privada ou pedido de avaliação. Traduz a recusa da RA para o atendente.
 * Todas as chamadas acontecem antes de qualquer DML: os logs são gravados só no fim.
 */
public with sharing class ReclameAquiRespostaService {

    public static final String ACAO_RESPOSTA_PUBLICA = 'RESPOSTA_PUBLICA';
    public static final String ACAO_MENSAGEM_PRIVADA = 'MENSAGEM_PRIVADA';
    public static final String ACAO_PEDIDO_AVALIACAO = 'PEDIDO_AVALIACAO';

    private static final String OBJETO_ORIGEM = 'Case';
    private static final String DETALHE_LOG = 'Resposta de Case no ' + ReclameAquiApiBase.SYSTEM_NAME;

    public class Pedido {
        public Id idCaso;
        public String acao;
        public String mensagem;

        public Pedido(Id idCaso, String acao, String mensagem) {
            this.idCaso = idCaso;
            this.acao = acao;
            this.mensagem = mensagem;
        }
    }

    public class Resultado {
        public Boolean sucesso;
        public String mensagem;

        public Resultado(Boolean sucesso, String mensagem) {
            this.sucesso = sucesso;
            this.mensagem = mensagem;
        }
    }

    public static List<Resultado> responder(List<Pedido> pedidos) {
        Map<Id, Case> casos = buscarCasos(pedidos);
        List<Resultado> resultados = new List<Resultado>();
        List<LogsDTO> logs = new List<LogsDTO>();

        for (Pedido pedido : pedidos) {
            resultados.add(processar(pedido, casos.get(pedido.idCaso), logs));
        }

        CodeLogger.insertLogsDirectly(logs);   // único DML, depois de todas as chamadas
        return resultados;
    }

    private static Resultado processar(Pedido pedido, Case caso, List<LogsDTO> logs) {
        if (caso == null || String.isBlank(caso.CA_IdTicketRA__c)) {
            return new Resultado(false, 'Este caso não veio do Reclame Aqui.');
        }
        ReclameAquiMultipartApiBase api = criarApi(pedido.acao);
        if (api == null) {
            return new Resultado(false, 'Ação desconhecida: ' + pedido.acao);
        }
        Boolean levaMensagem = pedido.acao != ACAO_PEDIDO_AVALIACAO;
        if (levaMensagem && String.isBlank(pedido.mensagem)) {
            return new Resultado(false, 'Escreva a mensagem antes de enviar.');
        }

        Map<String, String> campos = new Map<String, String>{ 'id' => caso.CA_IdTicketRA__c };
        if (levaMensagem) {
            campos.put('message', pedido.mensagem);
        }

        try {
            api.enviar(campos);
        } catch (CalloutException e) {
            // A chamada nem chegou a ter resposta: a ApiBase não gerou log, então criamos um
            String motivo = 'Não foi possível falar com o Reclame Aqui: ' + e.getMessage();
            logs.add(CodeLogger.createLogDTO(
                ReclameAquiApiBase.SYSTEM_NAME, 'POST', DETALHE_LOG, ReclameAquiApiBase.NAMED_CREDENTIAL,
                null, null, OBJETO_ORIGEM, ReclameAquiTicketsService.STATUS_FALHA_INTERNA, UserInfo.getUserId(), motivo));
            return new Resultado(false, motivo);
        }

        List<LogsDTO> logsDaChamada = api.getLogs();
        if (api.isSuccess()) {
            logs.addAll(logsDaChamada);
            return new Resultado(true, 'Enviado ao Reclame Aqui. O status do caso é atualizado na próxima importação.');
        }

        String motivo = traduzirErro(api.getStatusCode(), api.getResponseBody());
        logsDaChamada[logsDaChamada.size() - 1].errorDescription = motivo;
        logs.addAll(logsDaChamada);
        return new Resultado(false, motivo);
    }

    private static Map<Id, Case> buscarCasos(List<Pedido> pedidos) {
        Set<Id> ids = new Set<Id>();
        for (Pedido pedido : pedidos) {
            ids.add(pedido.idCaso);
        }
        return new Map<Id, Case>([SELECT Id, CA_IdTicketRA__c FROM Case WHERE Id IN :ids WITH USER_MODE]);
    }

    // switch on String só aceita literais no when: por isso os textos e não as constantes
    private static ReclameAquiMultipartApiBase criarApi(String acao) {
        switch on acao {
            when 'RESPOSTA_PUBLICA' { return new ReclameAquiPostRespostaPublicaApi(); }
            when 'MENSAGEM_PRIVADA' { return new ReclameAquiPostMensagemPrivadaApi(); }
            when 'PEDIDO_AVALIACAO' { return new ReclameAquiPostPedidoAvaliacaoApi(); }
        }
        return null;
    }

    private static String traduzirErro(Integer status, String corpo) {
        if (status == 401) {
            return 'O Salesforce não conseguiu se autenticar no Reclame Aqui. Avise o administrador.';
        }
        if (status == 429) {
            return 'Limite de requisições do Reclame Aqui atingido. Tente de novo em 1 minuto.';
        }
        if (status >= 500) {
            return 'O Reclame Aqui está indisponível no momento. Tente de novo mais tarde.';
        }

        Integer codigo;
        String mensagemRa;
        try {
            Map<String, Object> erro = (Map<String, Object>) JSON.deserializeUntyped(corpo);
            codigo = erro.get('code') == null ? null : Integer.valueOf(erro.get('code'));
            mensagemRa = (String) erro.get('message');
        } catch (Exception e) {
            // Corpo fora do contrato {message, code}: cai na mensagem genérica abaixo
        }

        switch on codigo {
            when 4040 { return 'O ticket não existe mais no Reclame Aqui.'; }
            when 4090 { return 'O ticket está inativo no Reclame Aqui e não aceita novas mensagens.'; }
            when 4093 { return 'Ação indisponível: o ticket ainda não tem resposta pública ou a avaliação já foi solicitada.'; }
            when 40930 { return 'Essa mesma mensagem foi enviada há menos de 15 minutos.'; }
        }
        return 'O Reclame Aqui recusou o envio (HTTP ' + status + ')'
            + (String.isBlank(mensagemRa) ? '.' : ': ' + mensagemRa);
    }
}