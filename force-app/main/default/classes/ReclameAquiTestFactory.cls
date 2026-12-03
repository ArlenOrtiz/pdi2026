@IsTest
public class ReclameAquiTestFactory {

    // A SDO tem flows de demonstração (Einstein) que, ao criar um Case, leem os registros ATIVOS de
    // SDO_Service_Einstein_Agent_Helper__c. Teste não enxerga os dados da org: sem nenhum registro o flow
    // falha com "Missing required input parameter: helperConfig". Esta regra nunca casa com os nossos
    // Cases (não faz nada), só satisfaz o flow. Dinâmico, para compilar também em orgs sem esse objeto
    public static void prepararAutomacoesDeDemoDaSdo() {
        Schema.SObjectType tipo = Schema.getGlobalDescribe().get('SDO_Service_Einstein_Agent_Helper__c');
        if (tipo == null) {
            return;
        }
        SObject regra = tipo.newSObject();
        regra.put('Active__c', true);
        regra.put('Field__c', 'Subject');
        regra.put('Comparator__c', 'EQ');
        regra.put('Value__c', '__nunca_casa_com_ticket_ra__');
        insert regra;
    }

    public static Map<String, Object> ticket(String id, String modificadoEm) {
        return new Map<String, Object>{
            'id' => id,
            'source_external_id' => 'RA-' + id,
            'creation_date' => '2026-11-27T10:00:00.000Z',
            'last_modification_date' => modificadoEm,
            'active' => true,
            'ra_status' => new List<Integer>{ 5 },
            'customer' => new Map<String, Object>{
                'name' => 'Maria Souza',
                'email' => 'maria@exemplo.com'
            },
            'complaint_title' => 'Produto chegou quebrado',
            'complaint_content' => 'Recebi o produto com a tela trincada.',
            'interactions' => new List<Object>{
                interacao('INT-' + id, 1, 'Recebi o produto com a tela trincada.', '2026-11-27T10:00:00.000Z')
            },
            'rating' => '-1',
            'resolved_issue' => false,
            'request_evaluation' => false
        };
    }

    public static Map<String, Object> interacao(String id, Integer tipoId, String mensagem, String criadaEm) {
        return new Map<String, Object>{
            'ticket_interaction_id' => id,
            'ticket_interaction_type_id' => tipoId,
            'message' => mensagem,
            'creation_date' => criadaEm
        };
    }

    public static String corpoPagina(List<Object> tickets, Integer numero, Integer tamanho, Integer total) {
        return JSON.serialize(new Map<String, Object>{
            'data' => tickets,
            'meta' => new Map<String, Object>{
                'page' => new Map<String, Object>{ 'number' => numero, 'size' => tamanho },
                'total' => total
            }
        });
    }
}