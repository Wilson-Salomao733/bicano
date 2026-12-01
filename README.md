# Bicano

> Marketplace mobile e web de **serviços locais e trabalhos informais ("bicos") perto de você**.
> Quem precisa de um serviço encontra quem pode fazer — por proximidade, com perfil, chat e avaliação.

**Site:** [bicano.com.br](https://bicano.com.br) · **Apps:** Android e iOS (Expo / React Native, em repositório separado)

---

## O problema

No Brasil, contratar um serviço de bairro (frete, reforma, limpeza, ajuda pontual) ainda acontece por
**WhatsApp, indicação e grupos**. É lento, pouco confiável e sem histórico:

- quem **precisa** de um bico demora para achar alguém perto e de confiança;
- quem **oferece** o serviço depende do boca a boca e perde demanda;
- não existe um lugar único que una **localização, reputação e conversa** num fluxo só.

## A solução

O Bicano conecta **contratantes** e **prestadores** por **geolocalização**:

1. O contratante **publica um bico** (título, descrição, local no mapa) ou **busca profissionais** por perto.
2. O prestador **encontra bicos no raio** em que atua e abre uma conversa.
3. Os dois **combinam no chat**, fecham um acordo e, ao final, **avaliam um ao outro**.
4. A reputação (avaliações) fica no perfil e ajuda a próxima contratação.

O foco é o **trabalho informal e sob demanda**: simples de usar no celular, sem burocracia de cadastro de empresa.

## Funcionalidades

| Área | O que existe |
|---|---|
| **Descoberta por local** | Lista e busca de bicos por latitude/longitude e raio (cálculo de distância com Haversine), mapa interativo |
| **Busca de pessoas** | Busca de profissionais por profissão e palavras-chave, perfil público |
| **Publicar** | Criação de bico com localização escolhida no mapa; destaque de anúncio |
| **Chat** | Conversas entre contratante e prestador, notificações e leitura de mensagens |
| **Acordos e avaliações** | Acordo de serviço com aceite, confirmação de conclusão, disputa e avaliações |
| **Conta** | Cadastro com verificação de e-mail, login com e-mail/senha e **Google**, recuperação de senha, exclusão de conta |
| **Segurança** | JWT (Guardian), senhas com Argon2, bloqueio de usuários e denúncias |
| **Planos** | Três planos de assinatura (**Biquinho**, **Bicudo**, **Bicão**) com limites de raio e recursos diferentes; pagamento via Pix e Apple |
| **Backoffice** | Painel de administração: denúncias, administradores, configuração de planos |

## Arquitetura

```mermaid
flowchart LR
  Web["Web (React + Vite)"] -->|REST + JWT| API
  Mobile["App mobile (Expo)"] -->|REST + JWT| API
  API["API Phoenix (Elixir)"] --> PG[("PostgreSQL")]
  API --> Maps["Google Maps Platform\n(geocoding / autocomplete)"]
  API --> Storage["Object storage S3\n(fotos de perfil, URL pré-assinada)"]
  API --> Mail["SMTP\n(verificação e recuperação)"]
```

- **Monorepo:** `backend/` (API) e `bico-near-me/` (web). O app mobile vive em outro repositório.
- **Mesmo backend** atende web e mobile.

## Stack

- **Backend:** Elixir, Phoenix 1.8 (Bandit), Ecto, PostgreSQL (`binary_id`), Guardian (JWT), Argon2, Swoosh
- **Web:** React 19, TypeScript, Vite, TanStack Start/Router/Query, Tailwind CSS, Radix UI
- **Mobile:** Expo / React Native (repositório separado)
- **Integrações:** Google Identity (login), Google Maps Platform (mapa e geocoding), Asaas (Pix), Apple (assinatura)
- **CI:** GitHub Actions (testes do backend, lint/typecheck/build do front)

## Como rodar (2 minutos, com Docker)

Requisitos: Docker e Docker Compose.

```bash
git clone https://github.com/Wilson-Salomao733/bicano.git
cd bicano
cp .env.example .env          # os valores de exemplo bastam para subir localmente
docker compose up -d --build
```

| Serviço | URL |
|---|---|
| API | http://localhost:4010 |
| Web | http://localhost:5173 |
| Postgres | `localhost:5433` |

Teste rápido:

```bash
curl -s http://localhost:4010/api/health
```

> Login com Google e mapa precisam de chaves próprias (`GOOGLE_CLIENT_ID`, `GOOGLE_MAPS_*` no `.env`).
> Sem elas, o restante da API e do app funciona normalmente. Para pular a verificação de e-mail em
> desenvolvimento, use `BICO_SKIP_EMAIL_VERIFICATION=true`.

### Sem Docker

```bash
cd backend
mix deps.get && mix ecto.setup && mix phx.server     # API em http://localhost:4000

cd ../bico-near-me
npm install && npm run dev                           # web em http://localhost:5173
```

## Exemplos da API

```bash
# Bicos abertos num raio de 10 km (centro de São Paulo)
curl -s "http://localhost:4010/api/bicos?latitude=-23.5505&longitude=-46.6333&radius_km=10&limit=20"

# Detalhe de um bico
curl -s http://localhost:4010/api/bicos/<id>

# Login (retorna um JWT)
curl -s -X POST http://localhost:4010/api/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"email":"voce@email.com","password":"sua-senha"}'

# Perfil autenticado
curl -s http://localhost:4010/api/me -H "Authorization: Bearer <jwt>"
```

### Principais endpoints

| Método | Rota | Auth |
|---|---|---|
| `GET` | `/api/health` | — |
| `POST` | `/api/auth/register` · `/api/auth/login` · `/api/auth/google` | — |
| `GET` | `/api/bicos` · `/api/bicos/:id` · `/api/bicos/search` | — |
| `GET` | `/api/maps/geocode` · `/api/maps/reverse-geocode` · `/api/maps/autocomplete` | — |
| `GET` | `/api/subscriptions/plans` | — |
| `GET`/`PATCH`/`DELETE` | `/api/me` | JWT |
| `POST`/`PATCH`/`DELETE` | `/api/bicos` · `/api/bicos/:id` | JWT (dono) |
| `GET` | `/api/users/search` · `/api/users/:id/profile` | JWT |
| `GET`/`POST` | `/api/chats` · `/api/chats/:id/messages` | JWT |
| `POST` | `/api/chats/:id/agreements` · `/api/agreements/:id/accept` · `/api/agreements/:id/reviews` | JWT |
| `POST` | `/api/users/:id/block` · `/api/reports` | JWT |

## Testes

```bash
cd backend
MIX_ENV=test mix test          # requer Postgres acessível (variável PGPORT se não for a padrão)

cd ../bico-near-me
npm run build                  # validação de tipos e build do front
```

## Estrutura

```text
backend/        API Phoenix: contexts (accounts, jobs, chats, reviews, subscriptions...) e controllers
bico-near-me/   Web em React/TanStack Start (rotas em src/routes)
docker-compose.yml   Postgres + API + web para desenvolvimento
.env.example    Variáveis de ambiente (sem segredos)
```

## Status

A web está **em produção** em [bicano.com.br](https://bicano.com.br), e os apps Android e iOS usam a mesma API.
Este repositório é a versão pública do projeto, sem credenciais e sem histórico interno.

## Autor

Feito por **Wilson Salomão** — Nextoris Technology.

Veja também outros projetos: [VestibuQuiz](https://github.com/Wilson-Salomao733/vestibuquiz) ·
[Meu Menu 3D](https://github.com/Wilson-Salomao733/meumenu3d) ·
[GuestMatching](https://github.com/Wilson-Salomao733/guestmatching) ·
[Nextoris](https://github.com/Wilson-Salomao733/nextoris)
