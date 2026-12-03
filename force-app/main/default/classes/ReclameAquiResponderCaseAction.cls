/**
 * Ação invocável usada pelo Screen Flow "Responder no Reclame Aqui" do Case.
 * Camada fina: converte Entrada → Pedido do Service e Resultado → Saida.
 */
public with sharing class ReclameAquiResponderCaseAction {

    public class Entrada {
        @InvocableVariable(label='Id do caso' required=true)
        public Id idCaso;

        @InvocableVariable(label='Ação' description='RESPOSTA_PUBLICA, MENSAGEM_PRIVADA ou PEDIDO_AVALIACAO' required=true)
        public String acao;

        @InvocableVariable(label='Mensagem' description='Obrigatória na resposta pública e na mensagem privada')
        public String mensagem;
    }

    public class Saida {
        @InvocableVariable(label='Sucesso')
        public Boolean sucesso;

        @InvocableVariable(label='Mensagem de retorno')
        public String mensagem;
    }

    // callout=true avisa o Flow de que esta ação faz chamada externa
    @InvocableMethod(label='Responder no Reclame Aqui' category='Reclame Aqui' callout=true
        description='Envia resposta pública, mensagem privada ou pedido de avaliação do ticket ligado ao caso')
    public static List<Saida> responder(List<Entrada> entradas) {
        List<ReclameAquiRespostaService.Pedido> pedidos = new List<ReclameAquiRespostaService.Pedido>();
        for (Entrada entrada : entradas) {
            pedidos.add(new ReclameAquiRespostaService.Pedido(entrada.idCaso, entrada.acao, entrada.mensagem));
        }

        List<Saida> saidas = new List<Saida>();
        for (ReclameAquiRespostaService.Resultado resultado : ReclameAquiRespostaService.responder(pedidos)) {
            Saida saida = new Saida();
            saida.sucesso = resultado.sucesso;
            saida.mensagem = resultado.mensagem;
            saidas.add(saida);
        }
        return saidas;   // mesma ordem das entradas: é assim que o Flow casa cada saída com seu pedido
    }
}