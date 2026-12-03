/**
 * Nível 2 da hierarquia de APIs (IT-561 §4.2): o padrão do sistema de origem (Org Base).
 * Tudo que é comum às integrações com esse sistema fica aqui.
 */
public abstract class OrgOriginApiBase extends ApiBase {

    public static final String NAMED_CREDENTIAL = 'callout:CA_OrgBase';
    public static final String SYSTEM_NAME = 'Org Base';
    // Versão da REST API da org de origem, centralizada para todas as APIs do sistema
    public static final String API_PATH = '/services/data/v67.0';

    protected override String getBaseUrl() {
        return NAMED_CREDENTIAL;
    }

    protected override String getSystemName() {
        return SYSTEM_NAME;
    }
}
