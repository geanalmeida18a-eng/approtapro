# Motorista Pro

SaaS de controle de ganhos, despesas e lucro real para motoristas de aplicativo (Uber, 99, InDrive, Igo e outros).

App **estático** (HTML + CSS + JS, sem build) que se conecta ao **Supabase** para login e dados na nuvem. Sem Supabase configurado, roda em **modo demonstração** (dados só no navegador) — útil para testar offline.

## Arquivos

| Arquivo | Função |
|---|---|
| `index.html` | A aplicação completa. |
| `supabase-config.js` | Onde você cola a URL e a chave do seu Supabase. |
| `supabase-setup.sql` | Cria as tabelas, relacionamentos, segurança (RLS) e o cadastro automático. |
| `manifest.webmanifest`, `favicon.svg`, `icon-192.png`, `icon-512.png`, `apple-touch-icon.png` | Ícones / PWA. |
| `vercel.json` | Cache dos ícones. |

---

## Parte 1 — Banco de dados e login (Supabase)

### 1. Criar o projeto
1. Acesse **supabase.com** → **New project**. Guarde a senha do banco.
2. Espere ~2 min até o projeto ficar pronto.

### 2. Criar as tabelas
1. No menu lateral: **SQL Editor** → **New query**.
2. Cole todo o conteúdo de **`supabase-setup.sql`** e clique **RUN**.
3. Deve aparecer "Success". Isso cria as tabelas **profiles, settings, goals, trips, fuel_logs, maintenance, expenses, alerts**, ativa o **RLS** (isolamento por usuário) e o **trigger** que cria perfil/config/metas/alertas a cada novo cadastro.

### 3. Ativar a autenticação
1. **Authentication → Providers → Email**: deixe habilitado (login por e-mail/senha).
2. Para testar rápido sem confirmar e-mail: **Authentication → Providers → Email → “Confirm email”** pode ser desativado no começo (reative em produção).
3. (Opcional) **Google**: ative o provider Google e configure o OAuth para o botão "Continuar com Google".

### 4. Ligar o app ao Supabase
1. **Project Settings → API**. Copie:
   - **Project URL**
   - **anon public** key
2. Abra **`supabase-config.js`** e cole nos campos `url` e `anonKey`.

> A chave **anon** é pública por design — pode ficar no frontend. Quem protege os dados é o **RLS**: o Postgres só devolve as linhas do usuário logado. Um motorista nunca vê os dados de outro.

Pronto: ao abrir o app, o login/cadastro passam a ser reais, cada usuário vê só os próprios dados e aparece **"Olá, {nome} 👋"**.

### Testar localmente
Abra `index.html` no navegador. Como a integração usa CDN e login, o ideal é servir por HTTP:
```bash
npx serve .
# ou
python3 -m http.server 3000
```

---

## Parte 2 — Publicar na Vercel

### Opção A — via GitHub (recomendada)
```bash
git init
git add .
git commit -m "Motorista Pro - banco + auth + responsivo"
git branch -M main
git remote add origin https://github.com/SEU_USUARIO/motorista-pro.git
git push -u origin main
```
Depois: **vercel.com → Add New → Project → Import** o repositório → *Framework Preset* **Other** (Build Command e Output Directory em branco) → **Deploy**.

> Como as chaves ficam em `supabase-config.js` (anon key, pública), **não é necessário configurar variáveis de ambiente** na Vercel para esta versão estática.

### Opção B — via Vercel CLI
```bash
npm install -g vercel
vercel
vercel --prod
```

### Redirect do Supabase (importante em produção)
Depois do deploy, em **Supabase → Authentication → URL Configuration**, adicione sua URL da Vercel (ex.: `https://motorista-pro.vercel.app`) em **Site URL** e **Redirect URLs**. Isso faz a recuperação de senha e o Google OAuth voltarem para o app certo.

---

## Segurança (resumo)
- **RLS ativo** em todas as tabelas → isolamento multiusuário garantido no banco.
- Senhas são gerenciadas pelo **Supabase Auth** (hash seguro), o app nunca as armazena.
- A **anon key** no frontend é segura; nunca coloque a **service_role key** no app.
