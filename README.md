# Papa's Pizza

[**Abrir demo**](https://jcsvg.github.io/pizzaria/) · Cardápio e entrega simulada

Escolha os sabores, reserve um horário de retirada e acompanhe o pedido até o balcão.

Ruby 4.0.10, Rails 8.1, Flutter Web 3.47.4 e PostgreSQL 17.

[![Papa's Pizza · Cardápio e entrega simulada](docs/demo.png)](https://jcsvg.github.io/pizzaria/)

## Execução com Docker

Use Docker Compose e OpenSSL. Na raiz do clone, rode uma vez `sh configure` para gerar o arquivo local `.env` com valores aleatórios. O script preserva um arquivo existente.

```bash
git clone https://github.com/JCsvg/pizzaria.git
cd pizzaria
sh configure
docker compose up --build
```

Abra [localhost:8101](http://localhost:8101). Aguarde as migrações e os dados iniciais. Para parar sem perder dados, rode `docker compose down`.

A senha inicial dos perfis está em `DEMO_PASSWORD` no arquivo local. Consulte os e-mails no [Mailpit](http://localhost:8201). Nenhuma mensagem sai para a internet.

## Guia de uso e leitura do código

### Monte sua pizza

Toque em **Escolher** em um sabor, e em um segundo para montar meio a meio. Depois escolha o tamanho (Broto, Grande ou Família). Em **Borda e adicionais** dá para mudar a borda e marcar ingredientes; a borda tradicional já está no preço. **Adicionar e montar outra** guarda a pizza na comanda. O rodapé mostra o total e leva ao pagamento.

Uma Margherita de R$ 42,00 com borda de cheddar (R$ 9,00) e bacon (R$ 6,50) custa R$ 57,50. O carrinho agrupa apenas combinações iguais. Na comanda, o lápis permite editar uma delas.

As opções vêm de [Extra](api/app/models/extra.rb). O carrinho envia apenas os códigos em `extra_ids`. O servidor recusa códigos inválidos, repetidos ou duas bordas e guarda a composição de cada item com os preços da compra. Ao repetir um favorito, o carrinho usa os preços atuais e avisa se uma combinação saiu do cardápio.

### Da escolha à retirada

1. Adicione dois sabores e escolha um horário. Entre como `client@forno.test`. A lista de quantidades permanece no navegador enquanto você troca de tela.
2. Confirme e abra **Pedidos**. Confira o recibo no Mailpit. Marque o pedido como favorito, altere o preço de uma pizza no perfil administrativo e repita o favorito. O carrinho deve usar o preço novo e o recibo antigo deve manter o original.
3. Abra outra janela como `staff@forno.test`. Em **Cozinha**, avance o pedido de confirmado para preparo, pronto e retirado. O painel mostra as retiradas do dia e atualiza a cada 8 segundos.
4. Use `admin@forno.test` para editar pizzas, horários e equipe. Para testar o cadastro público, crie outra conta e copie o código de 6 dígitos no Mailpit. O código vale 15 minutos ou 5 tentativas.

### Por que a última vaga não é vendida duas vezes?

[Checkout](api/app/services/checkout.rb) abre uma transação e lê o horário com `FOR UPDATE`. A segunda compra espera. Quando a primeira termina, a segunda conta os pedidos ativos novamente. Se a capacidade foi atingida, a API responde 409 e o Flutter conserva o carrinho.

[Cart](web/lib/cart.dart) guarda quantidades. O servidor consulta os preços em centavos e copia cada preço para o item. O total de duas pizzas de R$ 42,00 é 8400, mesmo que o navegador envie 1 como preço. A notificação só entra na fila após a transação.

| Método | Rota após /api/v1 | Acesso |
|---|---|---|
| GET | /pizzas, /pickup_slots | Público |
| POST | /auth/signup, /auth/login, /auth/confirmation, /auth/confirmation/resend | Público |
| GET, DELETE | /me, /auth/logout respectivamente | Sessão |
| POST | /orders | Cliente confirmado |
| GET | /me/orders, /orders/:code | Titular |
| GET, POST, DELETE | /me/favorites, com /:id na remoção | Titular |
| GET, PATCH | /staff/orders, /staff/orders/:code/status | Equipe |
| GET, POST, PATCH, DELETE | /admin/pizzas, /admin/pickup_slots | Admin |
| GET, POST, PATCH | /admin/users | Admin |

Exemplo de corpo para `POST /api/v1/orders` com `Authorization: Bearer <token>`.

```json
{"pickup_slot_id":1,"items":[{"pizza_id":1,"quantity":2,"extra_ids":["cheddar","bacon"]}]}
```

[Rotas](api/config/routes.rb) · [Autenticação](api/app/controllers/sessions_controller.rb) · [Estados](api/app/models/order.rb) · [Testes da API](api/test/store_test.rb) · [Testes Flutter](web/test/cart_test.dart)

No modo com API, o carrinho e o token ficam em memória e recarregar a página encerra a sessão. A demonstração do Pages guarda comanda, pedidos e pontos no navegador (chave `papas.demo.v1`). Cada tela tem um endereço próprio, como `#/cozinha`.

Na demonstração, o pedido só anda quando a aba **Cozinha** o coloca no forno e libera para entrega. **Meus pedidos** mostra a etapa e tem **Pedir de novo**. O envio usa Active Job em memória, adequado para a demonstração. Para produção, use uma fila persistente.

![Borda de cheddar e bacon na Margherita](docs/detalhe.png)

<details><summary>Versão para celular</summary>

<img src="docs/mobile.png" width="320" alt="Montagem da pizza em 390 pixels">

</details>

## Desenvolvimento local

Use o mesmo `.env`. Pare a execução completa antes de iniciar o modo local. O mise lê as versões em [mise.toml](mise.toml). O banco de desenvolvimento fica em localhost:58501. A interface local usa [localhost:5174](http://localhost:5174).

```bash
mise trust
mise install
mise run setup
mise run dev
```

Em outro terminal, execute `mise run lint` e `mise run test`. Para isolar uma falha, rode `mise run backend` ou `mise run frontend`. Os testes de banco usam uma base separada com sufixo `_test`. A tarefa `mise run db:reset` apaga o volume deste projeto e recria os exemplos.

## Como revisar mudanças

Abra uma issue com o comportamento esperado. Crie uma branch como `feat/3-filtro` ou `fix/4-validacao`. Separe os commits por intenção, por exemplo `test: cobre entrada inválida` e `fix: valida os dados antes de salvar`. Abra um pull request para `main`, vincule a issue com `Closes #3` e confira o diff.

Considere a mudança pronta quando o fluxo principal e o caso de erro passarem, a documentação refletir a interface e as verificações do [CI](.github/workflows/ci.yml) estiverem verdes.

Implementação de referência para estudo, desenvolvida com assistência de IA.


## Fontes e fotografias

[Barlow e Barlow Condensed](web/fonts/OFL-barlow.txt) usam a licença SIL Open Font License 1.1.

Fotos ilustrativas do Pexels, armazenadas em [web/assets](web/assets). Os ingredientes de cada pizza estão na descrição do cardápio.

[Margherita](https://www.pexels.com/photo/delicious-margherita-pizza-with-fresh-toppings-31596394/) · [Calabresa](https://www.pexels.com/photo/delicious-pepperoni-pizza-with-fresh-basil-31450870/) · [Quatro queijos](https://www.pexels.com/photo/a-close-up-of-a-pizza-with-cheese-16022890/) · [Portuguesa](https://www.pexels.com/photo/pizza-with-egg-photo-845812/) · [Funghi](https://www.pexels.com/photo/close-up-photo-of-a-pizza-with-mushroom-slices-9514262/) · [Napolitana](https://www.pexels.com/photo/close-up-of-a-pizza-with-tomatoes-and-basil-6223177/)
