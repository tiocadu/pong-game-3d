# Pong 3D

Protótipo para Godot **4.1 ou superior**, sem assets ou plugins externos.

## Abrir e jogar

1. Abra o Godot e importe `project.godot` desta pasta.
2. Pressione **F6** com `main.tscn` aberta ou **F5** para executar o projeto.
3. Mova o **mouse** para controlar a raquete ciano em largura e altura.
4. **Clique ou Espaço** para sacar, inclusive após cada ponto. Primeiro a **7** vence.

**Esc** pausa/continua · **R** reinicia a partida · **M** liga/desliga o som · **H** liga/desliga a ajuda de chegada.

O controle **Ajuda: LIGADA/DESLIGADA (H)**, no canto superior direito, também alterna o quadrado dourado. A ajuda começa ligada e mantém sua escolha ao reiniciar a partida. Apenas esse marcador é ocultado; rastro, projeções e barra de profundidade continuam visíveis.

## Efeito na bola

Mova a raquete **durante o impacto**: um gesto lateral curva a bola para o lado do gesto; um gesto vertical dá efeito para cima ou para baixo. Quanto mais rápido o movimento, maior o efeito, até um limite. O movimento é medido na própria raquete: continuar empurrando o mouse quando ela já está no limite da arena não acrescenta efeito.

O slider **Sensibilidade do efeito**, no canto superior esquerdo, ajusta a transferência do gesto para rotação entre **0,25× e 2×**, inclusive durante a partida. **1×** mantém a sensação original; valores menores dão efeito mais suave, maiores dão mais efeito com o mesmo gesto. O limite máximo de rotação continua valendo. O ajuste afeta apenas impactos futuros do jogador, sem alterar a velocidade de movimento da raquete, a CPU ou uma bola que já está voando. Arrastar o slider não saca nem movimenta a raquete. O valor é mantido ao reiniciar a partida e volta a 1× ao reabrir o jogo.

A bola tem faixas que giram e um pequeno indicador **EFEITO %**. O efeito diminui no voo e nos ricochetes. Uma defesa com a raquete parada neutraliza a rotação anterior; acertar com a borda ainda altera o ângulo de saída. A previsão dourada acompanha a curva e os ricochetes. A CPU usa a mesma previsão, com atraso, imprecisão e velocidade limitada.

No macOS, pelo Terminal, dentro da pasta do projeto:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

## Como funciona

A câmera olha longitudinalmente para uma arena de 12 × 8 × 20 unidades. A bola rebate nas quatro paredes e nas raquetes, movimentando-se nos três eixos. A CPU tem velocidade e reação limitadas. Rebater com as bordas da raquete altera a direção; a velocidade cresce gradualmente até um limite.

As molduras e a grade mostram a profundidade. A raquete próxima é translúcida; o rastro, as projeções luminosas no chão e na parede e a barra inferior ajudam a localizar a bola. O pequeno quadrado dourado prevê sua chegada ao plano do jogador.

A cena e os controles ficam em `scripts/game.gd`; `main.tscn` é a entrada. `scripts/flight.gd` compartilha a dinâmica entre bola, previsão e CPU: força transversal proporcional ao produto vetorial entre rotação e velocidade, decaimento de spin e ricochetes. O voo usa passos fixos de 4 ms. Há limites de efeito e velocidade, além de avanço mínimo em profundidade para impedir órbitas ou bola presa. Cada raquete aplica novo spin a partir da velocidade de seu movimento no impacto.

## Validação

Teste automatizado para saque, paredes, raquetes, pontos, vitória, pausa, direção do spin, decaimento, neutralização, ajuda opcional e 80 trajetórias curvas com previsão e ricochetes:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/smoke.gd
```

O protótipo, a ajuda opcional e o efeito foram testados manualmente. O slider de sensibilidade foi revisado estaticamente. Os testes automatizados acima ainda precisam ser executados em um ambiente com Godot disponível.
