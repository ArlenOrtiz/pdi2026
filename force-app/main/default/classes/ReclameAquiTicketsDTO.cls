/**
 * DTO da integração Reclame Aqui → Case.
 * Traduz o JSON da RA API em objetos Apex tipados.
 * Não contém regra de negócio e não trata erros: um dado fora do contrato
 * lança exceção, que o Service converte em RESPOSTA_INVALIDA.
 */
public class ReclameAquiTicketsDTO {

    // Contrato da RA API: rating "-1" significa que o consumidor ainda não avaliou
    private static final String SEM_AVALIACAO = '-1';

    // ===== Estruturas =====

    /** Uma página da resposta (data + meta). */
    public class PaginaDTO {
        public Integer numero;          // meta.page.number
        public Integer tamanho;         // meta.page.size
        public Integer total;           // meta.total
        public List<TicketDTO> tickets = new List<TicketDTO>();
    }

    public class TicketDTO {
        public String id;                        // id (chave única do ticket)
        public String idPublico;                 // source_external_id
        public Datetime criadoEm;                // creation_date
        public Datetime modificadoEm;            // last_modification_date
        public Boolean ativo;                    // active
        public List<Integer> statusIds = new List<Integer>();   // ra_status
        public String nomeConsumidor;            // customer.name
        public String emailConsumidor;           // customer.email
        public String titulo;                    // complaint_title
        public String descricao;                 // complaint_content
        public Integer nota;                     // rating (nulo quando "-1")
        public Boolean resolvido;                // resolved_issue
        public Boolean podeSolicitarAvaliacao;   // request_evaluation
        public List<InteracaoDTO> interacoes = new List<InteracaoDTO>();
    }

    public class InteracaoDTO {
        public String id;               // ticket_interaction_id
        public Integer tipoId;          // ticket_interaction_type_id
        public String mensagem;         // message
        public Datetime criadaEm;       // creation_date
    }

    // ===== Ponto de entrada =====

    /** Converte o corpo da resposta de GET /tickets. */
    public static PaginaDTO parse(String corpo) {
        Map<String, Object> raiz = (Map<String, Object>) JSON.deserializeUntyped(corpo);

        PaginaDTO pagina = new PaginaDTO();
        Map<String, Object> meta = (Map<String, Object>) raiz.get('meta');
        if (meta != null) {
            pagina.total = paraInteiro(meta.get('total'));
            Map<String, Object> infoPagina = (Map<String, Object>) meta.get('page');
            if (infoPagina != null) {
                pagina.numero = paraInteiro(infoPagina.get('number'));
                pagina.tamanho = paraInteiro(infoPagina.get('size'));
            }
        }

        for (Object item : lerLista(raiz.get('data'))) {
            pagina.tickets.add(montarTicket((Map<String, Object>) item));
        }
        return pagina;
    }

    // ===== Montagem =====

    private static TicketDTO montarTicket(Map<String, Object> registro) {
        TicketDTO dto = new TicketDTO();
        dto.id = (String) registro.get('id');
        dto.idPublico = (String) registro.get('source_external_id');
        dto.criadoEm = paraDataHora(registro.get('creation_date'));
        dto.modificadoEm = paraDataHora(registro.get('last_modification_date'));
        dto.ativo = (Boolean) registro.get('active');

        for (Object status : lerLista(registro.get('ra_status'))) {
            dto.statusIds.add(paraInteiro(status));
        }

        // customer vem nulo quando o ticket não traz dados do consumidor
        Map<String, Object> consumidor = (Map<String, Object>) registro.get('customer');
        if (consumidor != null) {
            dto.nomeConsumidor = (String) consumidor.get('name');
            dto.emailConsumidor = (String) consumidor.get('email');
        }

        dto.titulo = (String) registro.get('complaint_title');
        dto.descricao = (String) registro.get('complaint_content');
        dto.nota = paraNota(registro.get('rating'));
        dto.resolvido = (Boolean) registro.get('resolved_issue');
        dto.podeSolicitarAvaliacao = (Boolean) registro.get('request_evaluation');

        for (Object item : lerLista(registro.get('interactions'))) {
            dto.interacoes.add(montarInteracao((Map<String, Object>) item));
        }
        return dto;
    }

    private static InteracaoDTO montarInteracao(Map<String, Object> registro) {
        InteracaoDTO dto = new InteracaoDTO();
        dto.id = (String) registro.get('ticket_interaction_id');
        dto.tipoId = paraInteiro(registro.get('ticket_interaction_type_id'));
        dto.mensagem = (String) registro.get('message');
        dto.criadaEm = paraDataHora(registro.get('creation_date'));
        return dto;
    }

    // ===== Conversão: nulo continua nulo; valor fora do contrato lança exceção =====

    private static List<Object> lerLista(Object valor) {
        return valor == null ? new List<Object>() : (List<Object>) valor;
    }

    private static Integer paraInteiro(Object valor) {
        return valor == null ? null : Integer.valueOf(String.valueOf(valor));
    }

    private static Integer paraNota(Object valor) {
        if (valor == null || String.valueOf(valor) == SEM_AVALIACAO) {
            return null;
        }
        return Integer.valueOf(String.valueOf(valor));
    }

    // A RA API devolve ISO 8601 em UTC (2026-11-27T19:27:05.000Z)
    private static Datetime paraDataHora(Object valor) {
        return valor == null
            ? null
            : (Datetime) JSON.deserialize('"' + String.valueOf(valor) + '"', Datetime.class);
    }
}